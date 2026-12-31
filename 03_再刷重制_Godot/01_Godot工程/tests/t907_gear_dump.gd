extends Node
## T907 启封全部武器、防具的卡面与实际能力导出；T1024 起兼做守门：导出后跑 装备卡核数.py，有对不上的就失败。
## 豁免一条条写在 03_转换工具/装备卡反查_人工判定.json（带原因）。
## 用法：godot --headless --audio-driver Dummy --path 01_Godot工程 res://tests/t907_gear_dump.tscn -- --out=<json>
const Kit := preload("res://tests/lib/tq_save_kit.gd")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "user://t907_gear.json"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	var kit := Kit.new("t907_gear_dump")
	XState.current = Kit.new_game()
	var all := {}
	var push_self := {}  # 哪种挂法按「自己挂的」封顶：装备卡反查.py 读这份，不另写
	for p in XTianqiGearCard._PUSH:
		push_self[RegEx.create_from_string("[A-Za-z]+").search(str(p[0])).get_string()] = XTianqiGearCard.push_self_cap(str(p[2]), str(p[1]))
	for db in ["Weapons", "Armors"]:
		var kind := "weapon" if db == "Weapons" else "armor"
		var ids: Array = range(1, XDB.table(db).size())
		if db == "Weapons":  # T938 二十节：加上 8301 起的表外深渊武器
			var extra := XTianqiAbyssWeapons.ids().filter(func(wid): return XTianqiAbyssWeapons.has_new("Weapons", int(wid)))
			extra.sort()
			ids.append_array(extra)
		for i in ids:
			var raw = XDB.rec(db, int(i)) if int(i) >= XDB.table(db).size() else XDB.table(db)[int(i)]
			if raw == null or raw.is_empty() or str(raw.get("name", "")).strip_edges() == "":
				continue
			var it := XGear.template(kind, int(i))
			if it.is_empty():
				continue
			var rows := XHelpCard.detail_rows(it, 300.0)
			var tags := XHelpCard.section_tags(rows, it)
			var r := []
			for k in rows.size():
				if tags[k] != "gap":
					r.append([tags[k], XHelpCard.plain(str(rows[k][0]))])
			var sl := XTianqiGear.stat_list([it])
			var v: Dictionary = sl[0] if not sl.is_empty() else {}
			var y: Dictionary = v.get("yep", {}) if v.get("yep") is Dictionary else {}
			var ys := {}
			for yk in y:
				var yv = y[yk]
				if yv == null or yv is float and yv == 0.0 or yv is int and yv == 0 or yv is Dictionary and yv.is_empty() or yv is Array and yv.is_empty() or yv is String and yv == "" or yv is bool and not yv:
					continue
				ys[yk] = yv
			XTianqiGearCard.trace = []
			var card := XTianqiGearCard.build(it) if XTianqiGearCard.applies(it) else {}
			var st: Dictionary = XTianqiGearCard.stats(it) if not card.is_empty() else {}
			var miss: Array = XTianqiGearCard.trace
			XTianqiGearCard.trace = null
			all["%s:%d" % ["W" if kind == "weapon" else "A", int(i)]] = {"name": it.name, "etype": int(it.get("etypeId", 0)), "lv": int(it.get("meta", {}).get("req_level", 0)),
				"grade": XQuality.grade(it), "params": XTianqiGear.effective_params(it), "bucket": XTianqiLedger.bucket_of(it),
				"note": str(v.get("note", "")), "traits": v.get("traits", []), "yep": ys, "rows": r, "stats": st, "miss": miss, "suits": XTianqiGearCard.suit_ids(it), "all_suits": raw.equipment.get("suits", []).map(func(x): return int(x)) if raw.get("equipment") is Dictionary else [],
				"fixed": [] if card.is_empty() else XTianqiGearCard.fixed_fx(it).texts, "mount": XTianqiGear.plain_mount(it), "state_names": _names(str(v.get("note", "")), v.get("traits", [])), "push_self": push_self, "state_loose": XTianqiGearCard.loose_states(str(v.get("note", "")), v.get("traits", [])), "custom": not card.is_empty() and not XTianqiGearCard.growth_rows(it).is_empty(),
				"card": {} if card.is_empty() else {"cells": card.cells, "nums": card.nums.map(func(q): return [q.num, q.name]), "affix": card.affix.map(func(q): return [q.num, q.name]), "suits": card.suits.map(func(q): return [q.head, q.text]), "rows": card.rows.map(func(q): return [q.head, q.text]), "desc": card.desc, "sub": card.sub, "detail": card.detail}}
	FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify(all))
	print("DUMP ", all.size())
	# T1024 守门：导出完直接核卡面与实际能力（装备卡核数.py 连带 装备卡反查.py），对不上判失败
	var log := []
	var script := ProjectSettings.globalize_path("res://").path_join("../03_转换工具/装备卡核数.py")
	var rc := OS.execute("python3", [script, ProjectSettings.globalize_path(out)], log, true)
	for line in str(log[0] if not log.is_empty() else "").split("\n"):
		if line.begins_with("✗") or line.begins_with("GEAR") or line.begins_with("反查"):
			print(line)
	var self_log := []
	var self_rc := OS.execute("python3", [script.get_base_dir().path_join("测试装备卡核数.py")], self_log, true)  # T1032：核对规则自己的用例
	if self_rc != 0:
		print(self_log)
	var ok := all.size() > 0 and rc == 0 and self_rc == 0
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": 1 if ok else 0, "total": 1, "count": all.size()}))
	get_tree().quit.call_deferred(0 if ok else 1)


## 这件挂的状态眼下叫什么（启封给一部分状态改了名）
func _names(note: String, traits: Array) -> Dictionary:
	var out := {}
	var ids := traits.filter(func(t): return int(t.code) == 32).map(func(t): return int(t.dataId))
	for m in RegEx.create_from_string("PushState(\\d+)|PushsubState(\\d+)").search_all(note):
		ids.append(int(m.get_string(1) + m.get_string(2)))
	for i in ids:
		var st := XDB.rec("States", i)
		out[str(i)] = str(st.get("name", ""))
		for e in st.get("effects", []):
			if e.has("id"):
				out[str(int(e.id))] = str(XDB.rec("States", int(e.id)).get("name", ""))
	return out
