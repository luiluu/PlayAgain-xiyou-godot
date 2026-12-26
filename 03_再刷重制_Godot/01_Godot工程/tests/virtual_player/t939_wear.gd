extends "res://tests/virtual_player/t939_solo_bench.gd"
## T939：只带 A（凡技）或只带 C（天技）增伤的装备，各有哪些开放角色穿得上（99 级，不看需求等级）。-- --out=<json>


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t939_wear_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XTianqiSkills.data()
	var s: XState = _build_state("B", "jiusi", {"field": [1, 13, 127, 96], "roles": ROLES, "helper": 71}, bench_floor, 75, "war", 1).state
	XState._become_current(s)
	var re := RegEx.create_from_string("<SkillTypesDvup([ABC]):\\s*([\\d.]+)")
	var items := []
	for kind in ["weapon", "armor"]:
		for i in range(1, XDB.table("Weapons" if kind == "weapon" else "Armors").size()):
			var r := XDB.rec("Weapons" if kind == "weapon" else "Armors", i)
			if not str(r.get("note", "")).contains("SkillTypesDvup"):
				continue
			var tags := {}
			for m in re.search_all(str(XHelpCard.gear_note_views(XGear.template(kind, i)).note)):
				tags[m.get_string(1)] = m.get_string(2).to_float()
			if tags.size() == 1 and not tags.has("B"):
				items.append({"kind": kind, "id": i, "name": str(r.name).strip_edges(), "tag": tags.keys()[0], "pct": tags.values()[0], "who": []})
	for aid in roster():
		if s.actor(aid) == null or not s.party.has(aid):
			XTianqi._joining = true
			s.add_actor(aid)
			XTianqi._joining = false
		var a: XActor = s.actor(aid)
		a.change_level_mv(99)
		for it in items:
			if a.can_equip(XGear.template(it.kind, it.id)):
				it.who.append(aid)
	var fh := FileAccess.open(out_path, FileAccess.WRITE)
	fh.store_string(JSON.stringify(items, " "))
	fh.close()
	print("T939_WEAR_DONE ", items.size())
	get_tree().quit.call_deferred(0)
