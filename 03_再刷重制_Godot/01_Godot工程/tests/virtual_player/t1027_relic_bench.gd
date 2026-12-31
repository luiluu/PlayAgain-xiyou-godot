extends "res://tests/virtual_player/t984_group_b_boss.gd"
## 【cc·T1027】专属法宝特效小量：T984 组 B 首领实战原样，多一个 --t1022=off 把特效整批关掉（装备、种子都不变），前后比。
##   godot --headless --audio-driver Dummy --path 01_Godot工程 -s res://tests/test_main_loop.gd res://tests/virtual_player/t1027_relic_bench.tscn -- --suite=rep --actors=93,95 --floors=28 --seeds=1 [--t1022=off] --out=<json>
## 云端用 --cell=<角色>-<on|off|old>-<几个敌人>，三样写在一起（云端量数.py 的 --each 只要一个键）；敌人数＝把 28 层守层者抄成几个。

var copies := 1


func _ready() -> void:
	var cell := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cell="):
			cell = Array(a.trim_prefix("--cell=").split("-"))
	if OS.get_cmdline_user_args().has("--t1022=off") or (cell.size() == 3 and cell[1] == "off"):
		XTianqiBase.TUNE_T1022 = false
		XTianqiSkills.reload_table()
	if cell.size() == 3 and cell[1] == "old":
		XTianqiRelicFx.AI = false  # T1037：法宝照戴，自动战斗照 T1018 的样子选招
	super()
	if cell.size() == 3:
		actors_arg = [int(cell[0])]
		copies = int(cell[2])


## 开打那一刻才加敌人：建档时数据库会重读，早加的会被冲掉
func _fight_troop(s: XState, troop: int, run_events: bool, logic: XBattleLogic) -> Dictionary:
	var members: Array = XDB.rec("Troops", troop).members
	var one: Array = members.duplicate(true)
	for i in copies - 1:
		members.append_array(one.duplicate(true))
	var r: Dictionary = super(s, troop, run_events, logic)
	members.resize(one.size())
	print("T1027_ENEMIES=", logic.enemies.size())
	if logic.enemies.size() != one.size() * copies:
		r.error = "敌人数不对：%d" % logic.enemies.size()
	return r
