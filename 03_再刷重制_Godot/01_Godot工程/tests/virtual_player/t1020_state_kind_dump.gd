extends "res://tests/virtual_player/t1020_debuff_probe.gd"
## T1020 返修 1：全库状态按各判定各算一遍，外加谁把它挂给谁（技能效果、普攻附着、敌人行动），给分类名单用。只读。
## 用法同 t1020_debuff_probe：--mode=luck --out=<json>


func _luck() -> Array:
	var lg := CastLogic.new()
	_begin(28, TEAM.duplicate(), lg)
	var src := {}
	var note := func(id: int, who: String) -> void:
		if id > 1:
			var d: Dictionary = src.get_or_add(id, {})
			d[who] = int(d.get(who, 0)) + 1
	var foe_ids := {}
	for e in XDB.table("Enemies"):
		if e is Dictionary and not e.is_empty():
			for act in e.get("actions", []):
				foe_ids[int(act.skillId)] = true
			for t in e.get("traits", []):
				if int(t.code) == 32:
					note.call(int(t.dataId), "敌普攻附着")
	for foe in [false, true]:
		for i in XDB.table("Skills").size():
			if foe and not foe_ids.has(i):
				continue
			var r: Dictionary = XDB.foe_skill(i) if foe else XDB.rec("Skills", i)
			if r.is_empty():
				continue
			var sc := int(r.get("scope", 0))
			var side := "自己" if sc == 11 else ("对手" if sc in [1, 2, 3, 4, 5, 6] else ("友方" if sc >= 7 else "无"))
			for ef in r.get("effects", []):
				if int(ef.code) == 21:
					note.call(int(ef.dataId), ("敌招→" if foe else "我招→") + side)
	for tb in ["Weapons", "Armors", "Actors", "Classes", "States"]:
		for r2 in XDB.table(tb):
			if r2 is Dictionary:
				for t2 in r2.get("traits", []):
					if int(t2.code) == 32:
						note.call(int(t2.dataId), "我普攻附着")
	var rows := []
	for i in range(XDB.table("States").size()) + range(XDB.table("States").size(), 20000):  # 表外的启封新状态也要（10801 起、11501 起、10940 起）
		var st := XDB.rec("States", i)
		if i <= 1 or st.is_empty() or str(st.get("name", "")) == "":
			continue
		rows.append({"id": i, "name": str(st.name), "raw": XSideStatus._tianqi_raw_kind(st, false), "tk": str(st.get("tianqiKind", "")), "kind_of": XBossStatus.kind_of(st), "harm": XBattleEval.harmful_state(i),
			"rune": XTianqiRunewords.is_debuff_state(i), "qiyin": XTianqiQiyinRule.debuff_state(i), "control": XEnemy.boss_control_state(i), "timing": int(st.get("autoRemovalTiming", 0)),
			"perm": XSideStatus.is_perm_state(st), "text": XTianqiGearCard.state_text(st), "src": src.get(i, {})})
	return rows
