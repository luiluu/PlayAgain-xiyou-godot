extends Node
## T1034 盘点（只量数，不是专项）：启封里带固定治疗值（elementAmplifyN["10"]）的全部来源、全部治疗招，
## 和各等级全身装辅助的单次治疗量（同等级档第一层、炼狱练度，不浮动、给自己）。
const LB := preload("res://tests/virtual_player/ladder_build.gd")
const TB := preload("res://tests/virtual_player/team_builder.gd")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1034_scan_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XTianqiCombat.FLAT_HEAL = false  # 分母不含固定值
	var built := LB.build(28, "lianyu", "lianyu", [124, 20, 39, 117], 10, 1034)
	for t in ["Weapons", "Armors", "States", "Skills", "Actors", "Classes", "Enemies"]:
		for r in XDB.table(t):
			if not r is Dictionary:
				continue
			var v: Dictionary = XGear.template("weapon" if t == "Weapons" else "armor", int(r.id)) if t in ["Weapons", "Armors"] else XDB.rec(t, int(r.id))
			var y = v.get("yep", {})
			var n := float((y.get("elementAmplifyN", {}) if y is Dictionary else {}).get("10", 0.0))
			var claim := RegEx.create_from_string("治疗值\\s*[+＋]\\s*\\d+").search(str(v.get("note", "")) + str(v.get("description", "")))
			if n != 0.0 or claim != null:
				print("SRC|%s|%d|%s|%s|et=%s|lv=%s|%s" % [t, int(r.id), r.name, n, str(r.get("etypeId", "")), str(XStarWarehouse.req_level(r)) if t in ["Weapons", "Armors"] else "", claim.get_string() if claim else ""])
	var by := {}
	for r in XDB.table("Skills") + XDB.table("Items"):
		if r is Dictionary and r.get("damage") is Dictionary:
			var is_item: bool = r.has("itypeId")
			var v := XDB.rec("Items" if is_item else "Skills", int(r.id))
			if int(v.damage.type) == 3:
				print("HEAL|%s|%d|%s|el=%d|rep=%d|scope=%d|%s" % ["I" if is_item else "S", int(r.id), r.name, int(v.damage.elementId), int(v.get("repeats", 1)), int(v.get("scope", 0)), str(v.damage.formula).left(90).replace("\n", " ")])
	var ids: Array = TB.candidates("lianyu").get("辅助", []) if TB.candidates("lianyu").has("辅助") else []
	print("SUPPORT|", ids)
	if ids.is_empty():
		for k in TB.candidates("lianyu"):
			for id in TB.candidates("lianyu")[k]:
				if id is int or id is float:
					if TB.role_of(int(id)) == "辅助":
						ids.append(int(id))
	print("SUPPORT2|", ids)
	var adds := {}  # 会加固定治疗值的招，和专项用同一张表
	for r in JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/xiyou_t1034_heal_skills.json")):
		if int(r[3]) == 1:
			adds[int(r[0])] = true
	var seen := {}
	for f in range(1, 37):  # 每个装备等级档只取第一层
		if seen.has(LB.gear_level(f)):
			continue
		seen[LB.gear_level(f)] = true
		for i in range(0, ids.size(), 4):  # 四人一队，只为一次建四个人的档
			var team: Array = ids.slice(i, i + 4)
			var b := LB.build(f, "lianyu", "lianyu", team, 0, 1034)
			var s: XState = b.state
			for id in team:
				var a: XActor = s.actor(int(id))
				a.hp = 1
				var out := []
				for sid in a.skill_ids:
					var sk := XDB.skill_for(a, int(sid))
					if adds.has(int(sid)) and int(sk.get("occasion", 0)) <= 1:
						var v := -XDamage.preview_hit(sk, a, a, {}) if int(sk.damage.type) == 3 else 0.0
						for e in sk.effects:
							if int(e.code) == 11:
								v += floorf((a.mhp * float(e.value1) + float(e.value2)) * a.rec)
						if v > 0.0:
							out.append("%d:%s:%d:r%d:s%d" % [int(sid), sk.name, roundi(v), int(sk.get("repeats", 1)), int(sk.get("scope", 0))])
				print("AMT|f%d|gl%d|%d|%s|mat=%d|%s" % [f, LB.gear_level(f), int(id), a.data().name, roundi(a.param(4)), " ; ".join(PackedStringArray(out))])
	print("T1034_SCAN_DONE")
	get_tree().quit.call_deferred(0)
