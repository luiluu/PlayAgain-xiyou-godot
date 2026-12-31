extends "res://tests/virtual_player/t984_group_b_boss.gd"
## 【cc·T1027】专属法宝特效小量：T984 组 B 首领实战原样，多一个 --t1022=off 把特效整批关掉（装备、种子都不变），前后比。
##   godot --headless --audio-driver Dummy --path 01_Godot工程 -s res://tests/test_main_loop.gd res://tests/virtual_player/t1027_relic_bench.tscn -- --suite=rep --actors=93,95 --floors=28 --seeds=1 [--t1022=off] --out=<json>
## 云端用 --cell=<角色>-<on|off>-<几个敌人>，三样写在一起（云端量数.py 的 --each 只要一个键）；敌人数＝把 28 层守层者抄成几个。


func _ready() -> void:
	var cell := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cell="):
			cell = Array(a.trim_prefix("--cell=").split("-"))
	if OS.get_cmdline_user_args().has("--t1022=off") or (cell.size() == 3 and cell[1] == "off"):
		XTianqiBase.TUNE_T1022 = false
		XTianqiSkills.reload_table()
	super()
	if cell.size() == 3:
		actors_arg = [int(cell[0])]
		var members: Array = XDB.rec("Troops", int(XGuardianRework.TROOPS[28])).members
		var one: Array = members.duplicate(true)
		for i in int(cell[2]) - 1:
			members.append_array(one.duplicate(true))
