extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T676】T013 3B 真气 18 条标池＋境底联动 开／关 对照量数：在 T438 D271 脚手架上跑，多一个参数 --t676=on|off。
## off＝XTianqiBrandRealm.LINKS_ENABLED=false（回退到 T514 3A，境底与换伤支照旧、3B 联动关闭），on＝全开（默认）。
## 其余参数同 t438_d271_benchmark.gd（如 --templates=A,B,C,D --floors=31,34,36 --lines=war --teams=1 --seeds=1,2,3 --out=...）。
## 不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑务必带 --audio-driver Dummy、临时 HOME。


func _ready() -> void:
	var on := true
	for a in OS.get_cmdline_user_args():
		if a == "--t676=off":
			on = false
	XTianqiBrandRealm.LINKS_ENABLED = on
	print("T676_BENCH|links_enabled=%s" % ("on" if on else "off"))
	super._ready()
