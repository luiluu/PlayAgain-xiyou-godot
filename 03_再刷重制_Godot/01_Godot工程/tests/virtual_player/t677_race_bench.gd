extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T677】3D 种族祝福（退终伤池、各族独立 ≤+15%）开／关 对照量数：在 T438 D271 脚手架上跑，多一个参数 --t677=on|off。
## off＝XRaceBattle.TIANQI_3D=false（退回 3D 前：原版 5～20% 阶表、进终伤池③），on＝true（默认）。
## 不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑务必带 --audio-driver Dummy。


func _ready() -> void:
	var on := true
	for a in OS.get_cmdline_user_args():
		if a == "--t677=off":
			on = false
	XTestMode.unlock_override = "user://__t677_no_test_mode_unlock__"
	XTestMode.state_override = "user://__t677_no_test_mode_state__"
	XRaceBattle.TIANQI_3D = on
	print("T677_BENCH|TIANQI_3D=%s|test_mode=%s" % ["on" if on else "off", str(XTestMode.enabled())])
	super._ready()
