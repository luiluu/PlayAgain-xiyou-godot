extends "res://tests/virtual_player/t527_trade_probe.gd"
## 【cc·T687】二次复量：全角色峰值。沿用 T527／T501 炼狱探针口径（t445 --book-build=lianyu --noisy），只多一个
## 试验开关 --cap-nine=0|1：在本进程内存里设 XTianqiLedger.CAP_NINE（N07 九线合用旧顶），代码默认值不动。
## 同一角色、同一种子跑 0 和 1 两遍，r_cap ＝ 峰值(0) ÷ 峰值(1)；不传时与 T527 探针逐字相同。
## 不是专项（不在 tests/ 顶层）。用法同 t527_trade_probe，多 --cap-nine=0|1；全库量要加 --force-all-tiers：
##   godot --headless --audio-driver Dummy --path <工程> -s res://tests/test_main_loop.gd \
##     res://tests/virtual_player/t687_peak_probe.tscn -- --tier=all --actors=... --book-build=lianyu --noisy --seed=1 --cap-nine=0 --out=<json>

var cap_nine_arg := -1


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cap-nine="):
			cap_nine_arg = int(a.substr(11))
	if cap_nine_arg >= 0:
		XTianqiLedger.CAP_NINE = cap_nine_arg != 0
	print("T687_PEAK|cap_nine=%s" % str(XTianqiLedger.CAP_NINE))
	super._ready()


func _run() -> void:
	super._run()
	report["cap_nine"] = XTianqiLedger.CAP_NINE
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(report, " "))
