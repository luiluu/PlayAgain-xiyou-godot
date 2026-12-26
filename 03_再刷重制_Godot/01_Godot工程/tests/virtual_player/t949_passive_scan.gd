extends Node
## 工具（不是专项）：T949 普查，启封里多少技能的说明卡会写「等级」；--old 按改前口径（不排除不涨级的被动、功法）。
## 用法：占槽.py --label T949 -- perl -e "alarm 600; exec @ARGV" -- 07_开发环境/godot --headless --audio-driver Dummy --path 01_Godot工程 res://tests/virtual_player/t949_passive_scan.tscn
const Kit := preload("res://tests/lib/tq_save_kit.gd")


func _ready() -> void:
	var kit := Kit.new("t949_passive_scan")
	var s := Kit.new_game("jianxian")
	var a: XActor = s.members()[0]
	var by := {}
	var odd := []
	for id in range(1, XDB.table("Skills").size()):
		var rec := XDB.rec("Skills", id)
		if rec.is_empty() or str(rec.get("name", "")) == "":
			continue
		var t := int(rec.get("stypeId", 0))
		var before := XSkillMastery.note_max(id) > 0 and not XTianqiSkillLevel.is_internal(a, id)
		var after := not XTianqiSkillText.info(a, id).is_empty()
		var k := "%d/%d" % [t, int(rec.get("occasion", 3))]
		var r: Array = by.get(k, [0, 0, 0])
		by[k] = [r[0] + 1, r[1] + int(before), r[2] + int(after)]
		if before and not after and not t in [4, 6]:
			odd.append([id, rec.name, t, int(rec.get("scope", 0)), int(rec.get("damage", {}).get("type", 0))])
		if after and t in [4, 6]:
			print("KEEP ", id, " ", rec.name, " ", k)
	for k in by:
		print("TYPE stype/occasion ", k, " 总 ", by[k][0], " 前 ", by[k][1], " 后 ", by[k][2])
	print("ODD ", odd.size(), " ", odd.filter(func(x): return x[4] > 0).size(), " ", odd.slice(0, 60))
	# 归并表里的被动，用本人看
	var group := []
	for aid in range(1, XDB.table("Actors").size()):
		for g in XTianqiSkillLevel.actor_groups(aid):
			for id in g.get("ids", []):
				if int(XDB.rec("Skills", int(id)).get("stypeId", 0)) in [4, 6]:
					var b = s.actor(aid)
					group.append([aid, id, not XTianqiSkillText.info(b, int(id)).is_empty()])
	print("GROUP ", group.size(), " 显示 ", group.filter(func(x): return x[2]).size(), " ", group.slice(0, 40))
	# 真学着的：每人自带的技能里，有练度却不再显示的
	var lost := []
	for aid in range(1, XDB.table("Actors").size()):
		if XTianqi._disabled(aid) or str(XDB.rec("Actors", aid).get("name", "")) == "":
			continue
		var b: XActor = s.actor(aid)
		for id in b.skill_ids:
			var rec := XDB.rec("Skills", int(id))
			if XTianqiSkillLevel.fixed(b, int(id)) and XSkillMastery.note_max(int(id)) > 0 and not int(rec.get("stypeId", 0)) in [4, 6]:
				lost.append([aid, id, rec.name, int(rec.stypeId)])
	print("ACTOR_NONPASSIVE_FIXED ", lost.size(), " ", lost.slice(0, 40))
	kit.teardown()
	get_tree().quit()
