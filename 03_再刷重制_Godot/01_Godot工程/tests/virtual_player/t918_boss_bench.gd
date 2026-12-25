extends "res://tests/virtual_player/t867_boss_bench.gd"
## 【cc·T918】首领实战：口径同 t867_boss_bench，被量的人换形态和法宝（--form= --arm=，见 t918_wear.gd）；--per-battle 开每场 1 次的退法

const W := preload("res://tests/virtual_player/t918_wear.gd")


func _build_state(tpl: String, diff: String, tinfo: Dictionary, f: int, lv: int, ln: String, bs: int) -> Dictionary:
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	var built: Dictionary = super(tpl, diff, tinfo, f, lv, ln, bs)
	var form := ""
	var arm := "relic"
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--form="):
			form = x.substr(7)
		elif x.begins_with("--arm="):
			arm = x.substr(6)
		elif x == "--per-battle":
			W.L.PER_BATTLE = true
	W.apply(built.state, int(tinfo.field[0]), form, arm)
	return built
