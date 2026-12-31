extends "res://tests/virtual_player/t1018_cast_trace.gd"
## 【cc·T1018】只读小查：① 启封运行时哪些封技／不能动的状态不会到期；② 普攻被换成技能的人，封战技／封魔时普攻还放不放得出


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1018p_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	var ids := []
	for tier in [XTier.WEAK, XTier.STRONG, XTier.SUPER]:
		for id in XTianqiSkills.ids(tier, true):
			if not XTianqi._disabled(int(id)) and not ids.has(int(id)):
				ids.append(int(id))
	ids.sort()
	print("ROSTER|%d|%s" % [ids.size(), ",".join(ids.map(func(x): return str(x)))])
	if not actors_arg.is_empty():  # --actors=从这个号往后
		ids = ids.filter(func(x): return x > int(actors_arg[0]))
	var first := true
	XActor.SEALED_ATTACK_BACK = false
	for id in ids:
		actors_arg = [id]
		var c: Dictionary = _build_cases()[0]
		var s: XState = _build_state("C", "lianyu", c.tinfo.duplicate(true), 28, floor_level_cap(28), lines[0], 20261230).state
		if first:
			first = false
			for i in range(1, 12000):
				var st := XDB.rec("States", i)
				if st.is_empty() or int(st.get("autoRemovalTiming", 0)) != 0:
					continue
				var seal: Array = st.get("traits", []).filter(func(t): return int(t.code) in [42, 44])
				if not seal.is_empty() or int(st.get("restriction", 0)) == 4:
					print("STATE0|%d|%s|封%s|限制%d|min%s" % [i, st.name, str(seal.map(func(t): return "%d:%d" % [t.code, t.dataId])), int(st.get("restriction", 0)), str(st.get("minTurns", 0))])
			for i in [272, 6, 320, 2745]:
				print("STATE|%d|auto%s|%s" % [i, str(XDB.rec("States", i).get("autoRemovalTiming")), str(XDB.rec("States", i).get("minTurns"))])
		var a := s.actor(id)
		var atk := int(a.attack_skill_id())
		var rec := XDB.rec("Skills", atk)
		if atk == 1:
			continue
		var L := XBattleLogic.new()
		L.state = s
		var row := []
		for st in [272, 2503]:
			a.state_ids.append(st)
			a.param_mark_dirty()
			row.append(a.traits_set(XBattler.TRAIT_STYPE_SEAL).has(int(rec.get("stypeId", 0))) and int(rec.get("stypeId", 0)) > 0)
			a.state_ids.erase(st)
			a.param_mark_dirty()
		print("ATK|%d|%s|%d|%s|类%d|封战技时放不出=%s|封魔时放不出=%s" % [id, XDB.rec("Actors", id).get("name", ""), atk, rec.get("name", ""), int(rec.get("stypeId", 0)), row[0], row[1]])
	print("T1018_DONE")
	get_tree().quit.call_deferred(0)
