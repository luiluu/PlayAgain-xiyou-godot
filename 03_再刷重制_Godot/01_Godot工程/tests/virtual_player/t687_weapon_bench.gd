extends "res://tests/virtual_player/t773_breaker_bench.gd"
## 【cc·T687】T773 武器对比台的逐种子版：同一口径、同一种子，另打每个种子「这把 ÷ 同级普通不朽」的比值（T687W 行），好看分布。
## 止戈另加三行假设：qiyin_b0／b1／b2＝同 qiyin，固有「每 10 段对敌方全体各补 5 段」的补段数临时改成 0／1／2，量完改回；
## 看止戈＋红印的倍数里它占多少、改小到几段才回到正常。只在测试进程里改内存里的表，不动游戏。跑法同 t773_breaker_bench。


func _burst_row() -> Dictionary:
	for w in XTianqiQiyinGear.data().weapons:  # weapons() 给的是副本，改它没用
		for fx in w.effects:
			if str(fx.get("code", "")) == "hit_count_burst":
				return fx
	return {}


func _one(id: int, gear: Dictionary, key: String, which: String, rule: String, sd: int) -> Dictionary:
	if not which.begins_with("qiyin_b"):
		return super(id, gear, key, which, rule, sd)
	var row := _burst_row()
	var keep = row.bonus_hits
	row.bonus_hits = int(which.substr(7))
	var out := super(id, gear, key, "qiyin", rule, sd)
	row.bonus_hits = keep
	return out


func _run() -> void:
	XMessageBox.auto = true
	for key in CASES:
		if only != "" and only != key:
			continue
		for id in CASES[key].actors:
			var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30]
			for r in gear[id]:
				r.slot = int(r.slot)
			gear[id] = gear[id].filter(func(r): return int(r.slot) != 0)
			for rule in ["", "hui", "mo"]:
				var m := {}
				var kinds := ["seal", "seal_off", "qiyin", "qiyin_same"]
				if key == "zhanfeng":
					kinds.append_array(["qiyin_b0", "qiyin_b1", "qiyin_b2"])
				for which in ["normal"] + kinds:
					var v := []
					for i in seeds:
						v.append(_one(int(id), gear, key, which, rule, 7730 + i * 101))
					m[which] = v
				for which in kinds:
					var r := []
					for i in seeds:
						r.append(snappedf(float(m[which][i].dpt) / maxf(1.0, float(m.normal[i].dpt)), 0.001))
					var srt: Array = r.duplicate()
					srt.sort()
					print("T687W|%s|%d %s|%s|%s|med=%.3f|min=%.3f|max=%.3f|acts=%s|seeds=%s" % [key, id, XDB.rec("Actors", id).name, rule if rule != "" else "无规则", which,
						(float(srt[(srt.size() - 1) / 2]) + float(srt[srt.size() / 2])) / 2.0, srt[0], srt[-1],
						"/".join(m[which].map(func(x): return str(x.acts))), "/".join(r.map(func(x): return str(x)))])
				print("T687W_DPT|%s|%d|%s|normal=%s" % [key, id, rule, "/".join(m.normal.map(func(x): return str(roundi(x.dpt))))])
	print("T687W_DONE")
	get_tree().quit()
