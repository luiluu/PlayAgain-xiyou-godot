extends Node
## T943 盘点（不是测试）：启封里所有带「元素承伤」（特性 11）的状态，以及哪些招、装备能把它挂到敌人身上。XIYOU_MEASURE=1 才跑
const Kit := preload("res://tests/lib/tq_save_kit.gd")


func _ready() -> void:
	_run.call_deferred()


## 表里任意深度出现 state／pick 之类的状态号
func _ids(v, out: Dictionary, key := "") -> void:
	if v is Dictionary:
		for k in v:
			_ids(v[k], out, str(k))
	elif v is Array:
		for x in v:
			_ids(x, out, key)
	elif (v is float or v is int) and (key.contains("state") or key in ["pick", "foe", "self", "extend"]):
		out[int(v)] = key


func _run() -> void:
	if OS.get_environment("XIYOU_MEASURE") == "":
		print('TEST_RESULT={"passed":1,"total":1,"note":"盘点脚本，没设 XIYOU_MEASURE"}')
		get_tree().quit.call_deferred(0)
		return
	var kit := Kit.new("t943_inv")
	var s := Kit.new_game()
	s.map_id = 4
	var want := {}
	for r in XDB.table("States"):
		if r == null or r.is_empty():
			continue
		var st := XDB.rec("States", int(r.id))
		var v := {}
		for t in st.get("traits", []):
			if int(t.code) == 11 and float(t.value) != 1.0:
				v[int(t.dataId)] = snappedf(float(v.get(int(t.dataId), 0.0)) + float(t.value) - 1.0, 0.001)
		if not v.is_empty():
			want[int(r.id)] = true
			print("STATE=", JSON.stringify({"id": int(r.id), "name": st.name, "add": v, "turns": [st.get("minTurns"), st.get("maxTurns"), st.get("autoRemovalTiming")], "bt": str(st.get("meta", {}).get("BuffType", ""))}))
	var push := RegEx.create_from_string("<(\\w*Push(?:sub)?State)0*(\\d+):\\s*(\\d+)")
	for r in XDB.table("Skills"):
		if r == null or r.is_empty():
			continue
		var sk := XDB.rec("Skills", int(r.id))
		var got := {}
		for e in sk.get("effects", []):
			if int(e.code) == 21 and want.has(int(e.dataId)):
				got[int(e.dataId)] = "效果 %d%%" % roundi(float(e.value1) * 100.0)
		for m in push.search_all(str(sk.get("note", ""))):
			if want.has(int(m.get_string(2))):
				got[int(m.get_string(2))] = "%s %s%%" % [m.get_string(1), m.get_string(3)]
		var more := {}
		_ids(XTianqiSkills.spec(int(r.id)), more)
		for i in more:
			if want.has(i) and not got.has(i):
				got[i] = "技能行 " + str(more[i])
		if not got.is_empty():
			print("SKILL=", JSON.stringify({"id": int(r.id), "name": sk.name, "scope": sk.scope, "type": sk.damage.type, "elem": sk.damage.elementId, "cd": str(sk.meta.get("Cooldown", "")), "states": got}))
	for tb in ["Weapons", "Armors"]:
		for r in XDB.table(tb):
			if r == null or r.is_empty() or str(r.name).strip_edges() == "":
				continue
			var kind := "weapon" if tb == "Weapons" else "armor"
			var it := XGear.template(kind, int(r.id))
			if it.is_empty():
				continue
			it = XTianqiSkills.gear_view(it)
			var got := {}
			for m in push.search_all(str(it.get("note", ""))):
				if want.has(int(m.get_string(2))):
					got["%s %s" % [m.get_string(1), m.get_string(2)]] = int(m.get_string(3))
			for t in it.get("traits", []):
				if int(t.code) == 32 and want.has(int(t.dataId)):
					got["附带 %d" % int(t.dataId)] = float(t.value)
			if not got.is_empty():
				print("GEAR=", JSON.stringify({"k": "%s:%d" % [kind, int(r.id)], "name": it.name, "states": got, "deleted": kind == "armor" and XTianqiGear.deleted_armor(int(r.id))}))
	kit.teardown()
	print('TEST_RESULT={"passed":1,"total":1,"note":"盘完"}')
	get_tree().quit.call_deferred(0)
