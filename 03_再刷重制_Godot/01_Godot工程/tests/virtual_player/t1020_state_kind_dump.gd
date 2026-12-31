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
	var live := camps()
	var rows := []
	for i in range(XDB.table("States").size()) + range(XDB.table("States").size(), 20000):  # 表外的启封新状态也要（10801 起、11501 起、10940 起）
		var st := XDB.rec("States", i)
		if i <= 1 or st.is_empty() or str(st.get("name", "")) == "":
			continue
		rows.append({"id": i, "name": str(st.name), "raw": XSideStatus._tianqi_raw_kind(st, false), "tk": str(st.get("tianqiKind", "")), "kind_of": XBossStatus.kind_of(st), "harm": XBattleEval.harmful_state(i),
			"rune": XTianqiRunewords.is_debuff_state(i), "qiyin": XTianqiQiyinRule.debuff_state(i), "control": XEnemy.boss_control_state(i), "timing": int(st.get("autoRemovalTiming", 0)),
			"perm": XSideStatus.is_perm_state(st), "text": XTianqiGearCard.state_text(st), "src": src.get(i, {}), "live": live.get(i, {})})
	return rows


## 启封实际生效的记录里（改写过的卡、装备），每个状态由谁挂给哪一边：{状态: {"own"／"foe": [来源…]}}。own＝出手方自己或队友
## 读：技能效果 21、普攻附着、<…PushState> 标记、动作序列 ADD STATE、公共事件里的加状态、改写表的 on_hit／foe_states／end_states／self_states／cast_pick
static func camps() -> Dictionary:
	var out := {}
	var put := func(id: int, side: String, who: String) -> void:
		if id > 1:
			var l: Array = out.get_or_add(id, {}).get_or_add(side, [])
			if not l.has(who):
				l.append(who)
	var foe_ids := {}
	for e in XDB.table("Enemies"):
		if e is Dictionary:
			for act in e.get("actions", []):
				foe_ids[int(act.skillId)] = true
	var push := RegEx.create_from_string("(?i)<([a-z]*Push[a-z]*State)\\s*0*(\\d+)")
	var add := RegEx.create_from_string("(?im)^\\s*ADD[ _]STATE\\s+([\\d, ]+)\\s*:\\s*([^\\n,]+)")
	for tb in ["Skills", "Items", "Weapons", "Armors", "Actors", "Classes", "States", "FoeSkills"]:
		var foe: bool = tb == "FoeSkills"
		var n: int = XDB.table("Skills" if foe else tb).size()
		for i in range(1, n):
			if foe and not foe_ids.has(i):
				continue
			var r: Dictionary = XDB.foe_skill(i) if foe else XDB.rec(tb, i)
			if r.is_empty():
				continue
			var who := "%s%d" % [tb, i]
			var sc := int(r.get("scope", 0))
			var to_foe := sc in [1, 2, 3, 4, 5, 6]
			for ef in r.get("effects", []) if tb in ["Skills", "Items", "FoeSkills"] else []:
				if int(ef.get("code", 0)) == 21:
					put.call(int(ef.dataId), "foe" if to_foe else "own", who)
			for t in r.get("traits", []) if not tb in ["Skills", "Items", "FoeSkills"] else []:
				if int(t.code) == 32:
					put.call(int(t.dataId), "foe", who)
			var note := str(r.get("note", ""))
			for m in push.search_all(note):
				var k := m.get_string(1).to_lower()
				put.call(int(m.get_string(2)), "own" if k in ["startpushstate", "startromactpushstate", "startwtpushstate", "pushsubstate", "recpushstate"] else "foe", who + ":" + m.get_string(1))
			for m in add.search_all(note):
				var spec := m.get_string(2)
				var mine := XTianqiSkills.seq_names_user(spec) or RegEx.create_from_string("(?i)friend|ally|allies").search(spec) != null or (not to_foe and not spec.to_lower().contains("opp") and not spec.to_lower().contains("enem"))
				for x in m.get_string(1).split(","):
					put.call(int(x), "own" if mine else "foe", who + ":序列")
	for ce in XDB.table("CommonEvents"):
		if ce is Dictionary:
			for c in ce.get("list", []):
				if int(c.code) == 313 and int(c.parameters[2]) == 0:
					put.call(int(c.parameters[3]), "own", "公共事件%d" % int(ce.id))
				elif int(c.code) == 333 and int(c.parameters[1]) == 0:
					put.call(int(c.parameters[2]), "foe", "公共事件%d" % int(ce.id))
	_walk(XTianqiSkills.data(), "", put)
	return out


static func _walk(o, path: String, put: Callable) -> void:
	if o is Array:
		for x in o:
			_walk(x, path, put)
		return
	if not o is Dictionary:
		return
	for k in o:
		var v = o[k]
		if k in ["foe_states", "on_hit", "end_states"] and v is Array:
			for r in v:
				if not r is Dictionary:
					continue
				var side := "own" if k == "end_states" and not str(r.get("to", "")).begins_with("target") else "foe"
				if r.has("state"):
					put.call(int(r.state), side, "改写表%s:%s" % [path, k])
				if r.get("stack") is Dictionary:
					put.call(int(r.stack.state), side, "改写表%s:%s" % [path, k])
				for x in r.get("pick", []):
					put.call(int(x), side, "改写表%s:%s" % [path, k])
		elif k == "self_states" and v is Array:
			for x in v:
				put.call(int(x), "own", "改写表%s:self_states" % path)
		elif k == "foe" and (v is float or v is int):
			put.call(int(v), "foe", "改写表%s:cast_pick" % path)
		elif k == "boss" and v is Dictionary:
			for x in v.values():
				if x is float or x is int:
					put.call(int(x), "foe", "改写表%s:boss" % path)
		_walk(v, path + "/" + str(k), put)
