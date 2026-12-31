extends "res://tests/virtual_player/t984_group_b_boss.gd"
## 【cc·T1027】专属法宝特效小量：T984 组 B 首领实战原样，多一个 --t1022=off 把特效整批关掉（装备、种子都不变），前后比。
##   godot --headless --audio-driver Dummy --path 01_Godot工程 -s res://tests/test_main_loop.gd res://tests/virtual_player/t1027_relic_bench.tscn -- --suite=rep --actors=93,95 --floors=28 --seeds=1 [--t1022=off] --out=<json>


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--t1022=off"):
		XTianqiBase.TUNE_T1022 = false
		XTianqiSkills.reload_table()
	super()
