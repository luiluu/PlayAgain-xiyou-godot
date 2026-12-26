extends "res://tests/xiyou_tianqi_card_cast.gd"
## 工具（不是专项）：T939 逐招列出「原表 A／B／C 标签 → 档次」，并列出每件装备等来源的标签与卡面。
## 用法：07_开发环境/godot --headless --audio-driver Dummy --path 01_Godot工程 res://tests/t939_audit.tscn -- --out=<json>


static func label_of(rec: Dictionary) -> String:
	var p = JSON.parse_string(str(rec.get("meta", {}).get("SkillTypes", "[]")))
	return "".join(PackedStringArray(p.map(func(x): return str(x)))) if p is Array else ""


func _ready() -> void:
	kit = Kit.new("t939_audit")
	_run.call_deferred()


func _run() -> void:
	var out_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_path = arg.substr(6)
	if out_path == "":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		kit.teardown()
		get_tree().quit.call_deferred(0)
		return
	var out := {"skills": [], "loose": [], "sources": []}
	Kit.new_game("zhengdao")
	var text_only := "--sources" in OS.get_cmdline_user_args()
	var want := {} if text_only else _wanted()
	var more := {} if text_only else _extra(want)
	for id in more:
		want.get_or_add(id, []).append_array(more[id])
	var seen := {}
	for id in want:
		var a := _solo(id).actor(id)
		a.change_level_mv(99)
		for sid in want[id]:
			var r := XDB.rec("Skills", sid)
			seen[int(sid)] = true
			out.skills.append({"id": int(sid), "name": str(r.name), "actor": id, "who": str(XDB.rec("Actors", id).name), "label": label_of(r), "tier": XTianqiSkillCategory.tier_of(a, sid),
				"sub": XTianqiSkillCategory.is_followup_sub(a, sid), "root": XTianqiSkillLevel.root(a, sid), "panel": not panel_lines(sid, a).is_empty(), "stype": int(r.get("stypeId", 0)), "extra": id == STAND_IN})
	# 表里没列到、可是带标签的伤害招
	for sid in ([] if text_only else range(1, 20000)):
		if seen.has(sid):
			continue
		var r := XDB.rec("Skills", sid)
		if r.is_empty() or not int(r.get("damage", {}).get("type", 0)) in [1, 2, 5, 6]:
			continue
		var t := XTianqiSkillCategory.tier_of(null, sid)
		var l := label_of(r)
		if l != "" or t != "":
			out.loose.append({"id": sid, "name": str(r.name), "label": l, "tier": t, "kind": str(XTianqiSkills.spec(sid).get("kind", ""))})
	var re := RegEx.create_from_string("<SkillTypesDvup([A-Za-z]+):\\s*([\\d.]+)%?>")
	for tab in ["Weapons", "Armors", "Skills", "States", "Items"]:
		for i in range(1, 20000):
			var r := XDB.rec(tab, i)
			if r.is_empty():
				continue
			var kind: String = {"Weapons": "weapon", "Armors": "armor", "Skills": "skill", "Items": "item"}.get(tab, "")
			var v := r
			if kind in ["weapon", "armor"]:
				v = r.duplicate(false)
				v["kind"] = kind
				v = XHelpCard.gear_note_views(v)
			var src := str(v.get("note", "")) + str(v.get("description", ""))
			if not src.contains("SkillTypesDvup") and _old.search(src.replace("<SkillTypes:", "")) == null:
				continue  # 只有原文里有旧说法或带标签的才排卡面，省时间
			var tags := {}
			for m in re.search_all(str(v.get("note", ""))):
				tags[m.get_string(1)] = float(tags.get(m.get_string(1), 0.0)) + m.get_string(2).to_float()
			var lines := []
			if kind != "":
				for row in XHelpCard.content(v, kind, false, 4000.0):
					lines.append(XHelpCard.plain(str(row[0])))
			else:
				lines = [XPartyStatusPanel.description(v)]
			var hit := lines.filter(func(x): return _old.search(x) != null)
			var raw := _raw(str(v.get("note", "")))
			var skin := JSON.stringify(XHelpCard.skin_card_data(XHelpCard.content(v, kind, false, 4000.0), v, null)) if kind != "" else ""
			if _old.search(skin) != null:
				hit.append("皮肤卡：" + _old.search(skin).get_string())
			if not tags.is_empty() or not hit.is_empty() or not raw.is_empty():
				out.sources.append({"tab": tab, "id": i, "name": str(r.name), "tags": tags, "lines": hit, "raw": raw, "new": lines.filter(func(x): return _new.search(x) != null)})
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(out, " "))
		f.close()
	print("T939_AUDIT skills=", out.skills.size(), " loose=", out.loose.size(), " sources=", out.sources.size())
	var ok: bool = (out.sources as Array).size() > 0
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": 1 if ok else 0, "total": 1, "skills": (out.skills as Array).size(), "sources": (out.sources as Array).size()}))
	get_tree().quit.call_deferred(0 if ok else 1)


func _raw(note: String) -> Array:
	var out := []
	for t in XInlayBook.pos_texts(note) if not XTianqiTierDvup.ENABLED else _pos(note):
		if _old.search(t) != null:
			out.append(t)
	return out


func _pos(note: String) -> Array:
	XTianqiTierDvup.ENABLED = false
	var out := XInlayBook.pos_texts(note)
	XTianqiTierDvup.ENABLED = true
	return out


static var _old := RegEx.create_from_string("(?:[1１]\\s*[-～~–—至到]\\s*(?:30|45)|(?:^|[^\\d])(?:30|40|45))\\s*级?[^，,;；。]{0,8}技|视为\\s*(?:1\\s*[-～~]\\s*)?(?:30|40|45)|三阶技|3阶技|SkillTypes")
static var _new := RegEx.create_from_string("[凡玄天]技|技能伤害")
