extends "res://tests/virtual_player/t773_breaker_bench.gd"
## 【cc·T687】T773 武器对比台的逐种子版：同一口径、同一种子，另打每个种子「这把 ÷ 同级普通不朽」的比值（T687W 行），好看分布。
## 止戈的假设改法（--kinds 里写 qiyin_b<补段>r<每段增伤%>）：固有「每 10 段对敌方全体各补 5 段」的补段数、红印流派「同一次行动每多打一段后面 +5%」的百分比，
## 再加 h<次数> 就是红印「攻击次数 +1」改成加几次（h0＝不加）。临时改成给的数，量完改回；看倍数各占多少、改到多少才回到正常。只在测试进程里改内存里的表，不动游戏。
## 跑法同 t773_breaker_bench，另加：--actors-only=<号,…>、--rules=none,hui,mo、--kinds=<逗号分隔，默认五种>、
## --add-actors=<号,…>（CASES 之外另加的人，如 171 甚尔）、--foes=2（两只木桩，伤害合计）、
## --caps（只量普通不朽武器：旧合用顶 CAP_NINE 关 ÷ 开，T687CAP 行，看拆顶让它涨多少）。
var actors_only := []
var add_actors := []
var rules := ["", "hui", "mo"]
var kinds := ["seal", "seal_off", "qiyin", "qiyin_same"]
var caps := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actors-only="):
			actors_only = Array(a.substr(14).split(",")).map(func(x): return int(x))
		elif a.begins_with("--add-actors="):
			add_actors = Array(a.substr(13).split(",")).map(func(x): return int(x))
		elif a.begins_with("--rules="):
			rules = Array(a.substr(8).split(",")).map(func(x): return "" if x == "none" else x)
		elif a.begins_with("--kinds="):
			kinds = Array(a.substr(8).split(","))
		elif a == "--caps":
			caps = true
	preload("res://tests/virtual_player/t687_peak_probe.gd").t838_off_from_args()  # T838：--t838=0 改前对照（木桩台继承这里）
	super()


func _fx_row(list: Array, code: String) -> Dictionary:
	for fx in list:
		if str(fx.get("code", "")) == code:
			return fx
	return {}


func _one(id: int, gear: Dictionary, key: String, which: String, rule: String, sd: int) -> Dictionary:
	if not which.begins_with("qiyin_b"):
		return super(id, gear, key, which, rule, sd)
	var d: Dictionary = XTianqiQiyinGear.data()  # weapons()／school() 给的是副本，改它没用，要改原表
	var burst := {}
	for w in d.weapons:
		if str(w.key) == "zhige":
			burst = _fx_row(w.effects, "hit_count_burst")
	var ramp := _fx_row(d.schools.hong.mark, "combo_hit_ramp_pct")
	var more := _fx_row(d.schools.hong.mark, "extra_hits")
	var keep := [burst.bonus_hits, ramp.value, more.value]
	var hs := which.substr(7).split("h")
	var v := hs[0].split("r")
	if hs.size() > 1:
		more.value = int(hs[1])
	burst.bonus_hits = int(v[0])
	if v.size() > 1:
		ramp.value = int(v[1])
	var out := super(id, gear, key, "qiyin", rule, sd)
	burst.bonus_hits = keep[0]
	ramp.value = keep[1]
	more.value = keep[2]
	return out


func _run() -> void:
	XMessageBox.auto = true
	for key in CASES:
		if only != "" and only != key:
			continue
		for id in CASES[key].actors + add_actors:
			if not actors_only.is_empty() and not actors_only.has(int(id)):
				continue
			CT.JOIN_ALL = add_actors.has(id)  # 超强者（171 甚尔）建档时会被原版入队限制挡掉；CASES 里的人不动，口径同前
			var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30]
			for r in gear[id]:
				r.slot = int(r.slot)
			gear[id] = gear[id].filter(func(r): return int(r.slot) != 0)
			for rule in rules:
				var m := {}
				if caps:
					var rc := []
					for i in seeds:
						var two := []
						for on in [true, false]:
							XTianqiLedger.CAP_NINE = on
							two.append(float(_one(int(id), gear, key, "normal", rule, 7730 + i * 101).dpt))
						rc.append(snappedf(two[1] / maxf(1.0, two[0]), 0.001))
					print("T687CAP|%s|%d %s|%s|off/on=%s" % [key, id, XDB.rec("Actors", id).name, rule if rule != "" else "无规则", "/".join(rc.map(func(x): return str(x)))])
					continue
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
