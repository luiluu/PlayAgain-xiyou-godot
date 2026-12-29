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
	_seq(want)
	_scripts(want)
	_code(want)
	_tables(want)
	kit.teardown()
	print('TEST_RESULT={"passed":1,"total":1,"note":"盘完"}')
	get_tree().quit.call_deferred(0)


## 动作序列里的 Add State（启封改写之后实际要跑的那份）
func _seq(want: Dictionary) -> void:
	var add := RegEx.create_from_string("(?i)^ADD[ _]STATE[ ](\\d+(?:\\s*,\\s*\\d+)*)")
	for tb in ["Skills", "Items"]:
		for r in XDB.table(tb):
			if r == null or r.is_empty():
				continue
			var sk := XDB.rec(tb, int(r.id))
			var q = sk.get("yepSeq", {})
			if not q is Dictionary:
				continue
			for ph in q:
				for i in q[ph].size():
					var c: Array = q[ph][i]
					var m := add.search(str(c[0]))
					if m == null:
						continue
					for x in m.get_string(1).split(","):
						if want.has(int(x)):
							var cond: Array = q[ph].slice(maxi(0, i - 3), i).map(func(y): return str(y[0])).filter(func(y): return y.to_lower().begins_with("if"))
							print("SEQ=", JSON.stringify({"tb": tb, "id": int(r.id), "name": sk.name, "state": int(x), "to": c[1] if c.size() > 1 else [], "if": cond}))


## 公共事件、敌群事件、状态脚本：指令 313／333 和 addState(…)、状态效果里的 add_state
func _scripts(want: Dictionary) -> void:
	var js := RegEx.create_from_string("addState\\((\\d+)\\)")
	for tb in ["CommonEvents", "Troops", "States"]:
		for r in XDB.table(tb):
			if r == null or r.is_empty():
				continue
			var rec := XDB.rec(tb, int(r.id))
			var hit := {}
			_cmds(rec, want, hit)
			for m in js.search_all(JSON.stringify(rec)):
				if want.has(int(m.get_string(1))):
					hit["脚本 " + m.get_string(1)] = true
			if not hit.is_empty():
				print("EVENT=", JSON.stringify({"tb": tb, "id": int(r.id), "name": rec.get("name", ""), "hit": hit.keys()}))


func _cmds(v, want: Dictionary, hit: Dictionary) -> void:
	if v is Array:
		for x in v:
			_cmds(x, want, hit)
	elif v is Dictionary:
		var p = v.get("parameters", [])
		if int(v.get("code", 0)) == 333 and p is Array and p.size() > 2 and int(p[1]) == 0 and want.has(int(p[2])):
			hit["333 敌人 %d" % int(p[2])] = true
		if int(v.get("code", 0)) == 313 and p is Array and p.size() > 3 and int(p[2]) == 0 and want.has(int(p[3])):
			hit["313 我方 %d" % int(p[3])] = true
		if str(v.get("op", "")) == "add_state" and want.has(int(v.get("id", 0))):
			hit["%s → %s %d" % [v.get("phase", ""), v.get("who", ""), int(v.id)]] = true
		for k in v:
			_cmds(v[k], want, hit)


## .gd 里写死的：add_state／_state_add／sequence_add_state／效果 21 用到的常量或数字
func _code(want: Dictionary) -> void:
	var con := RegEx.create_from_string("(?m)^(?:const|static var|var) (\\w+)(?::\\s*\\w+)?\\s*:?=\\s*(\\d+)\\b")
	var use := RegEx.create_from_string("(?:add_state|_state_add)\\((?:[^,()]+, )?(\\w+)\\)|\"dataId\": (\\w+)")
	var dirs := ["res://modes/xiyou"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for x in DirAccess.get_directories_at(d):
			dirs.append(d + "/" + x)
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".gd"):
				continue
			var src := FileAccess.get_file_as_string(d + "/" + f)
			var named := {}
			for m in con.search_all(src):
				named[m.get_string(1)] = int(m.get_string(2))
			var seen := {}
			for m in use.search_all(src):
				var w := m.get_string(1) + m.get_string(2)
				var id: int = int(w) if w.is_valid_int() else int(named.get(w, 0))
				if want.has(id) and not (m.get_string(2) != "" and id < 20):
					seen[id] = w
			if not seen.is_empty():
				print("CODE=", JSON.stringify({"file": f, "states": seen}))


## 数据表：天启篇各表里状态类字段写到的（弱者词条、七印、宝珠、深渊武器、套装……；技能表、书表上面已查，状态归池名单不算挂）
func _tables(want: Dictionary) -> void:
	for f in DirAccess.get_files_at("res://modes/xiyou/tianqi_data"):
		if not f.ends_with(".json") or f in ["skill_rework.json", "general_books.json", "damage_ledger.json"]:
			continue
		var out := {}
		_ids(JSON.parse_string(FileAccess.get_file_as_string("res://modes/xiyou/tianqi_data/" + f)), out)
		var hit := out.keys().filter(func(i): return want.has(i))
		if not hit.is_empty():
			print("TABLE=", JSON.stringify({"file": f, "states": hit.map(func(i): return "%d（%s）" % [i, out[i]])}))
