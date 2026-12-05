extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T672】2E 单件套装拆归固定词条（额不变）D271 五档基准队拆前／拆后对照量数脚手架。
## 在 T438 D271 脚手架上跑，继承 T689 VP_TEST_MODE 护栏；只测不改游戏本体与数值表。
## 附加参数：
##   --fixed-on=0|1      XTianqiSuitFixed.ENABLED（0＝拆前、1＝拆后，默认 1）
##   --inject-single=0|1 0＝D271 原配装；1＝全队装备追加代表单件套（#8 缝合小刀、#106 狄佳恩、#194 魔星、#3 幸运7）实测拆前拆后逐场精确相等

var fixed_on := 1
var inject_single := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fixed-on="):
			fixed_on = int(a.substr(11))
		elif a.begins_with("--inject-single="):
			inject_single = int(a.substr(16))
	XTianqiSuitFixed.ENABLED = (fixed_on != 0)
	print("T672_BENCH|fixed_on=%d|inject_single=%d" % [fixed_on, inject_single])
	super._ready()


func _fight_floor(s: XState, f: int, ln: String, sd: int) -> Dictionary:
	XState._become_current(s)
	if inject_single != 0:
		for a in s.battle_members():
			_inject_single_suits(a)
	var rec := super._fight_floor(s, f, ln, sd)
	rec["fixed_on"] = fixed_on
	rec["inject_single"] = inject_single
	return rec


static func _inject_single_suits(a: XActor) -> void:
	var targets := [8, 106, 194, 3]
	var ti := 0
	for i in range(a.equips.size()):
		if ti >= targets.size():
			break
		var e = a.equips[i]
		if not (e is Dictionary) or e.is_empty():
			continue
		var eq: Dictionary = (e.get("equipment", {}) as Dictionary).duplicate(true)
		var ss: Array = (eq.get("suits", []) as Array).duplicate()
		if not ss.has(targets[ti]):
			ss.append(targets[ti])
		eq["suits"] = ss
		e["equipment"] = eq
		ti += 1
	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()
