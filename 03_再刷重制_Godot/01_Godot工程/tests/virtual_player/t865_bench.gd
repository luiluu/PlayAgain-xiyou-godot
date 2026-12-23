extends "res://tests/virtual_player/t687_full_dummy.gd"
## 【cc·T865】改招前后的单人木桩对照（T687 满养成口径：证道、75 级、31 层、12 回合）：同一套装备、同一种子，只切 XTianqiBase.TUNE_T865。
## --ids=<号,…> --foes=1|3 --seeds=3 [--learn=<技能号,…>]；每人打印 T865B|号|敌数|改前|改后|逐种子比
var learn := []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--learn="):
			learn = Array(a.substr(8).split(",")).map(func(x): return int(x))
	super()


func _weapon(which: String, key: String, s: XState, sd: int) -> Dictionary:
	var a: XActor = s.battle_members()[0]
	for k in learn:
		if not a.skill_ids.has(k):
			a.learn_skill(k)
	return super(which, key, s, sd)


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	rb = RB.new()
	XTianqiLedger.CAP_NINE = false
	for id in ids:
		var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao").get(30, {})
		if not gear.has(id):
			print("T865B_SKIP|%d" % id)
			continue
		for r in gear[id]:
			r.slot = int(r.slot)
		var m := {false: [], true: []}
		for i in seeds:
			for on in [false, true]:
				XTianqiBase.TUNE_T865 = on
				XTianqiSkills.reload_table()
				XTianqiOrbs.clear_cache()
				m[on].append(float(_one(int(id), gear, "zhanfeng", "full", "", 7730 + i * 101).dpt))
		var r := []
		for i in seeds:
			r.append(snappedf(m[true][i] / maxf(1.0, m[false][i]), 0.001))
		print("T865B|%d %s|foes=%d|before=%s|after=%s|ratio=%s" % [id, XDB.rec("Actors", id).name, foes, str(m[false].map(roundi)), str(m[true].map(roundi)), str(r)])
	rb.free()
	print("T865B_DONE")
	get_tree().quit()
