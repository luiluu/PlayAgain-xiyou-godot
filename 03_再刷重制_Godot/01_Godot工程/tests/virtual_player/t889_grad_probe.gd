extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【cc·T889】31～36 层毕业模板（D271 标尺）版的取数：参数同 t438_d271_benchmark，另加 --tap-out=<json>，格式同 t889_base_probe。
## 不是专项，单独跑带 --audio-driver Dummy。

var _tap := {}
var _tap_out := ""
var _cur_floor := 0


func _ready() -> void:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--tap-out="):
			_tap_out = x.substr(10)
	XTianqiResist.ON = false  # 量的是旧公式下的有效攻击
	XDamage.pass_tap = _on_tap
	super._ready()


func _fight_floor(s: XState, f: int, ln: String, sd: int) -> Dictionary:
	_cur_floor = f
	return super._fight_floor(s, f, ln, sd)


func _on_tap(r: Dictionary) -> void:
	var side := "out" if r.a is XActor and r.b is XEnemy else "in" if r.a is XEnemy and r.b is XActor else ""
	if side == "" or float(r.value) <= 0.0:
		return
	var id := int(r.a.actor_id) if side == "out" else int(r.b.actor_id)
	_tap.get_or_add(str(_cur_floor), {}).get_or_add(side, []).append([id, r.item, snappedf(r.weights[0], 0.001), snappedf(r.weights[1], 0.001),
		roundi(r.att[0]), roundi(r.att[1]), roundi(r.res[0]), roundi(r.res[1]),
		snappedf(float(r.rates.get("eff_p_rate", 1.0)), 0.0001), snappedf(float(r.rates.get("eff_m_rate", 1.0)), 0.0001), snappedf(r["pass"], 0.00001), roundi(r.value)])


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE and _tap_out != "":
		FileAccess.open(_tap_out, FileAccess.WRITE).store_string(JSON.stringify(_tap))
