extends "res://tests/virtual_player/t687_peak_probe.gd"
## 【cc·T865】宿傩单招峰值：T687 峰值探针口径，另把神灶（目标已被斩过）、神灶：开（领域里准备 3 层，自动放）的场面搭好强制量。
## 用法同 t687_peak_probe，多 --t865=0：关掉 TUNE_T865 量改前。各招一行 T865P|技能|整次施放|逐段


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--t865=0"):
		XTianqiBase.TUNE_T865 = false
		XTianqiSkills.reload_table()
	super()


func _prime(logic, a, e, sk: Dictionary) -> void:
	super(logic, a, e, sk)
	if XSukuna.own(a) and int(sk.id) == 10232:
		XSukuna.target_data(e).charged = true


func _cast_whole(logic, u, sk: Dictionary, e, facs: Dictionary, input_landing := false) -> Dictionary:
	if not XSukuna.own(u) or int(sk.id) != 10233:
		return super(logic, u, sk, e, facs, input_landing)
	logic._state_add(u, XSukuna.DOMAIN)
	XSukuna.temp(u).domain = 1
	XSukuna.temp(u).prep = 3
	XStateEffects.force_critical = true
	var segs := []
	_collect_hits(XSukuna.open(logic, u), e, segs)
	XStateEffects.force_critical = false
	return {"segs": segs, "landing": 10233, "landing_skill": sk, "cf": 1.0, "tail": [], "tail_dropped": [], "tail_suspect": []}


func _measure_lianyu(s: XState, a: XActor, tier: String) -> Dictionary:
	var row := super(s, a, tier)
	for r in row.get("lianyu", {}).get("cast_peaks", []) + row.get("lianyu", {}).get("forced_main", []):
		print("T865P|%d %s|%d|%s" % [int(r.skill), r.skill_name, int(r.peak), str(r.segments.map(func(x): return roundi(x)))])
	return row
