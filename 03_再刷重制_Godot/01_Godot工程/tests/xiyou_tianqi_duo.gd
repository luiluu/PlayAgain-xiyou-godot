extends Node
## T631 芙空 181、咩咩子 182 K1 骨架（XTianqiDuo；设计 v1.8 1.3 习得等级表、3.8／4.6 进阶、第七节 K1）专项：
## 一、记录：占位记录改挂职业 179／180，仍是占位角色；183～187 不动；
## 二、职业 learnings 照 1.3（不分方向的），66 级以后为空；技能壳 10660～10694 名字齐、不接效果、在表外新招号段（10701）之前；
## 三、进阶行：两人 30／40／55／60＋超越极限 I～IV＋本阶被动，咩咩子第五次 65 级只学碎棘成钢，歼世资格＝进阶 5 次；
## 四、等级门：各在表列等级拿到表列内容，没到等级的不提前给；65 级全部到手；芙空方向技能 branch_skills 查表；
## 五、西游档：开放了也隐藏、停用、XTier 不认、图鉴不列、候选池没有；
## 六、天启篇：没开放不进名单与候选池；开放（unlock_override，解锁归 K4）后按超强者进候选池；基础表、六维读 placeholders 段；
## 七、开关 ENABLED 关掉回到占位。

const IDS := [181, 182]
var passed := 0
var total := 0


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", name, " ", JSON.stringify(detail))


func _run() -> void:
	XMessageBox.auto = true
	XTianqiPlaceholders.unlock_override = {}
	_records()
	_skills()
	_advance_rows()
	_tianqi_levels()
	_xiyou()
	_tianqi_roster()
	_switch()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


func _records() -> void:
	XState.current = null
	var f := XDB.rec("Actors", 181)
	var m := XDB.rec("Actors", 182)
	check("records_names", str(f.get("name", "")) == "芙空" and str(m.get("name", "")) == "咩咩子", [f.get("name"), m.get("name")])
	check("records_class", int(f.classId) == 179 and int(m.classId) == 180 and bool(f.get("_tq_placeholder", false)) and bool(m.get("_tq_placeholder", false)))
	check("fukong_replace_attack", str(f.note).contains("<Replace Attack: %d>" % XTianqiDuo.SILVER_THRUST) and str(m.note) == "", [f.note, m.note])
	check("others_untouched", [183, 184, 185, 186, 187].all(func(id): return int(XDB.rec("Actors", id).classId) == 11) and int(XDB.rec("Actors", 11).classId) == 11
			and str(XDB.rec("Actors", XGojo.ACTOR).name) == "五条悟")
	for id in IDS:
		var c := XDB.rec("Classes", XTianqiDuo.CLASS[id])
		var rows: Array = (c.get("learnings", []) as Array).map(func(l): return [int(l.level), int(l.skillId)])
		check("class_learnings_%d" % id, rows == XTianqiDuo.LEARN[id], rows)
		check("class_cap65_%d" % id, rows.all(func(r): return r[0] >= 1 and r[0] <= 65), rows)
	check("gojo_class_untouched", str(XDB.rec("Classes", XGojo.CLASS).name) == "最强咒术师")


func _skills() -> void:
	var bad := []
	for id in XTianqiDuo.SKILLS:
		var r := XDB.rec("Skills", int(id))
		var d: Array = XTianqiDuo.SKILLS[id]
		if str(r.get("name", "")) != d[0] or not (r.get("effects", [1]) as Array).is_empty() or (d[1] and int(r.damage.type) != 0):
			bad.append(id)
	check("skill_shells", bad.is_empty(), bad)
	check("skill_count", XTianqiDuo.SKILLS.size() == XTianqiDuo.LAST_SKILL - XTianqiDuo.FIRST_SKILL + 1, XTianqiDuo.SKILLS.size())
	check("skill_range_before_new", XTianqiDuo.LAST_SKILL < 10701 and XTianqiSkills.has_new(10701) and not XDB.rec("Skills", 10701).is_empty()
			and (XDB.table("Skills") as Array).size() <= 10701, (XDB.table("Skills") as Array).size())
	check("gojo_skills_untouched", str(XDB.rec("Skills", XGojo.STRIKE).name) == "咒力打击" and str(XDB.rec("Skills", XTianqiGojoTrial.FUGA).get("name", "")) != "")
	var learned := {}
	for id in IDS:
		for r in XTianqiDuo.LEARN[id]:
			learned[r[1]] = true
	for dir in XTianqiDuo.BRANCH:
		for r in XTianqiDuo.BRANCH[dir]:
			for s in r[1]:
				learned[s] = true
	for a in XTianqiDuo.FUKONG_ADV + XTianqiDuo.MIEMIEZI_ADV + [XTianqiDuo.STEEL_TRANSFORM]:
		learned[a] = true
	check("every_skill_has_source", XTianqiDuo.SKILLS.keys().all(func(id): return learned.has(id)), XTianqiDuo.SKILLS.keys().filter(func(id): return not learned.has(id)))


func _advance_rows() -> void:
	XAdvance._rows = []
	for id in IDS:
		var rows := XAdvance.rows().filter(func(r): return int(r.actor) == id)
		rows.sort_custom(func(a, b): return int(a.num) < int(b.num))
		var adv: Array = XTianqiDuo.FUKONG_ADV if id == 181 else XTianqiDuo.MIEMIEZI_ADV
		var want_levels := [30, 40, 55, 60] if id == 181 else [30, 40, 55, 60, 65]
		check("adv_levels_%d" % id, rows.map(func(r): return int(r.level)) == want_levels and rows.map(func(r): return int(r.num)) == range(want_levels.size()),
				rows.map(func(r): return [r.num, r.level]))
		var learn_ok := true
		for i in 4:
			learn_ok = learn_ok and rows[i].learn == [XTianqiDuo.BEYOND[i], adv[i]]
		check("adv_learn_%d" % id, learn_ok, rows.map(func(r): return r.learn))
		check("adv_max_%d" % id, rows.all(func(r): return int(r.max) == want_levels.size()))
	var fifth := XAdvance.rows().filter(func(r): return int(r.actor) == 182 and int(r.num) == 4)
	check("miemiezi_fifth_only_qualification", fifth.size() == 1 and fifth[0].learn == [XTianqiDuo.STEEL_TRANSFORM], fifth)
	check("gojo_rows_kept", XAdvance.rows().any(func(r): return int(r.actor) == XGojo.ACTOR))


func _new_tianqi() -> XState:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, "lianyu", [w[0], w[1], w[2]])
	XTianqi.take_pending()
	XState.current = s
	return s


func _knows_at(id: int, lv: int) -> Array:
	var a: XActor = XState.current.actor(id)
	a.change_level(lv)
	return a.skill_ids.duplicate()


func _tianqi_levels() -> void:
	var s := _new_tianqi()
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	check("tianqi_unlocked_visible", IDS.all(func(id): return not XTianqiPlaceholders.hidden(id, s) and not XImportedBalance.is_hidden_actor(id)))
	# 每个表列等级：前一级没有、这一级有
	var bad := []
	for id in IDS:
		for r in XTianqiDuo.LEARN[id]:
			var lv: int = r[0]
			s.actors.erase(id)
			if lv > 1 and _knows_at(id, lv - 1).has(r[1]):
				bad.append(["early", id, lv, r[1]])
			s.actors.erase(id)
			if not _knows_at(id, lv).has(r[1]):
				bad.append(["missing", id, lv, r[1]])
	check("learn_at_level", bad.is_empty(), bad)
	s.actors.erase(181)
	var f65 := _knows_at(181, 65)
	check("fukong_65_all_common", XTianqiDuo.LEARN[181].all(func(r): return f65.has(r[1])) and not XTianqiDuo.BRANCH.values().any(func(rows): return rows.any(func(r): return (r[1] as Array).any(func(x): return f65.has(x)))))
	s.actors.erase(182)
	var m65 := _knows_at(182, 65)
	check("miemiezi_65_all", XTianqiDuo.LEARN[182].all(func(r): return m65.has(r[1])) and not m65.has(XTianqiDuo.STEEL_TRANSFORM))
	for id in IDS:
		s.actors.erase(id)
		var hi := _knows_at(id, 99)
		s.actors.erase(id)
		var lo := _knows_at(id, 65)
		hi.sort()
		lo.sort()
		check("nothing_after_65_%d" % id, hi == lo, [hi, lo])
	check("branch_none", XTianqiDuo.branch_skills("", 65).learn.is_empty() and XTianqiDuo.branch_skills("chiyao", 34).learn.is_empty())
	check("branch_chiyao", XTianqiDuo.branch_skills("chiyao", 35).learn == [XTianqiDuo.RED_OVERLOAD, XTianqiDuo.SONIC_RING, XTianqiDuo.RED_CANNON]
			and XTianqiDuo.branch_skills("chiyao", 64).replace == [XTianqiDuo.SONIC_DASH] and XTianqiDuo.branch_skills("chiyao", 65).learn.has(XTianqiDuo.BURNOUT)
			and not XTianqiDuo.branch_skills("chiyao", 65).learn.has(XTianqiDuo.ERODE))
	check("branch_kewen", XTianqiDuo.branch_skills("kewen", 35).replace == [XTianqiDuo.SONIC_DASH, XTianqiDuo.CHEST_VALVE]
			and not XTianqiDuo.branch_skills("kewen", 64).learn.has(XTianqiDuo.ERODE) and XTianqiDuo.branch_skills("kewen", 65).learn.has(XTianqiDuo.ERODE))
	# 进阶门：咩咩子做完四阶、64 级不能进第五次，65 级可以，做完拿到资格和碎棘成钢
	s.actors.erase(182)
	var m: XActor = s.actor(182)
	m.change_level(64)
	s.actor_advance[182] = 4
	s.gold = 99999999
	s.gain_item(186, 99)
	s.gain_item(180, 99)
	var lack := XAdvance.missing(s, m)
	check("fifth_gate_64", lack.any(func(t): return str(t).begins_with("等级64/65")) and not XTianqiDuo.annihilation_ready(s), lack)
	m.change_level(65)
	check("fifth_gate_65", XAdvance.missing(s, m).is_empty(), XAdvance.missing(s, m))
	check("fifth_done", XAdvance.advance(s, m) and XAdvance.rank(s, 182) == 5 and XTianqiDuo.annihilation_ready(s) and m.skill_ids.has(XTianqiDuo.STEEL_TRANSFORM)
			and XAdvance.row(s, 182) == null)
	s.actors.erase(181)
	var f: XActor = s.actor(181)
	f.change_level(59)
	s.actor_advance[181] = 3
	check("fukong_fourth_gate_60", XAdvance.missing(s, f).any(func(t): return str(t).begins_with("等级59/60")))
	f.change_level(60)
	check("fukong_fourth_done", XAdvance.missing(s, f).is_empty() and XAdvance.advance(s, f) and f.skill_ids.has(XTianqiDuo.FUKONG_ADV[3]) and f.skill_ids.has(1244)
			and XAdvance.row(s, 181) == null)
	# 基础表、六维（placeholders 段）
	check("base_line_row", XTianqiBase.has_actor(181) and XTianqiBase.has_actor(182) and XTianqiBase.actor_mult(181, "agi") > XTianqiBase.actor_mult(182, "agi"))
	var sd := XTianqiSixDim.of_actor(181)
	var sm := XTianqiSixDim.of_actor(182)
	check("six_dim_v11", [sd.output, sd.survive, sd.speed, sd.wit, sd.resolve, sd.support] == ["S", "D", "SS", "A", "C", "E"]
			and [sm.output, sm.survive, sm.speed, sm.wit, sm.resolve, sm.support] == ["S", "B", "B", "B", "A", "E"], [sd, sm])
	XTianqiPlaceholders.unlock_override = {}
	s.actors.erase(181)
	s.actors.erase(182)
	XState.current = null


func _xiyou() -> void:
	var s := XState.new_game_blank()
	XState.current = s
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}  # 开放了西游档也看不到
	var shown := []
	for id in IDS:
		if not XImportedBalance.is_disabled_actor(id) or not XImportedBalance.is_hidden_actor(id) or XActorBook.index_ids().has(id) \
				or XTier.tier_of(id) != "" or XTianqiSkills.tier_of(id) != "" or XTier.ids(XTier.SUPER).has(id):
			shown.append(id)
	check("xiyou_hidden", shown.is_empty(), shown)
	for id in IDS:
		s.add_actor(id)
	check("xiyou_cannot_join", IDS.all(func(id): return not s.party.has(id) and not s.actors.has(id)), s.party)
	check("xiyou_actor_not_created", IDS.all(func(id): return s.actor(id) != null and not s.actors.has(id)))  # 事件、脚本取角色拿到临时对象，不建不存
	check("xiyou_six_dim_neutral", XTianqiSixDim.of_actor(181) == XTianqiSixDim.neutral())
	XTianqiPlaceholders.unlock_override = {}
	XState.current = null


func _pooled() -> Array:
	var out := []
	for key in ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]:
		var p := XTianqi.pool(key)
		for tier in p:
			for id in p[tier]:
				if IDS.has(int(id)):
					out.append([key, tier, int(id)])
	return out


func _tianqi_roster() -> void:
	var s := _new_tianqi()
	check("locked_not_tiered", IDS.all(func(id): return XTianqiSkills.tier_of(id, true) == "" and not XTianqiSkills.ids(XTier.SUPER, true).has(id)))
	check("locked_not_pooled", _pooled().is_empty(), _pooled())
	var sup: Array = (XTianqiSkills.data().tiers[XTier.SUPER] as Array).map(func(v): return int(v))
	check("super_roster_19", sup.size() == 19 and IDS.all(func(id): return sup.has(id)), sup)
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	check("unlocked_super", IDS.all(func(id): return XTianqiSkills.tier_of(id, true) == XTier.SUPER and XTianqiSkills.ids(XTier.SUPER, true).has(id)))
	var p := _pooled()
	check("unlocked_pooled_super_only", not p.is_empty() and p.all(func(r): return r[1] == XTier.SUPER) and p.any(func(r): return r[0] == "lianyu"), p)
	check("unlocked_not_in_low_pool", not p.any(func(r): return r[0] == "xunchang"), p)
	XTianqiPlaceholders.unlock_override = {}
	XState.current = null


func _switch() -> void:
	XTianqiDuo.ENABLED = false
	for t in ["Actors", "Classes", "Skills", "Plugins"]:
		XDB._tables.erase(t)
	XAdvance._rows = []
	check("off_back_to_placeholder", int(XDB.rec("Actors", 181).classId) == 11 and str(XDB.rec("Actors", 181).name) == "芙空")
	check("off_no_class", str(XDB.rec("Classes", 179).get("name", "")) == "")
	check("off_no_skill", str(XDB.rec("Skills", XTianqiDuo.SILVER_THRUST).get("name", "")) == "")
	check("off_no_rows", not XAdvance.rows().any(func(r): return IDS.has(int(r.actor))))
	XTianqiPlaceholders.unlock_override = {181: true}
	check("off_not_tiered", XTianqiSkills.tier_of(181, true) == "")
	XTianqiPlaceholders.unlock_override = {}
	XTianqiDuo.ENABLED = true
	for t in ["Actors", "Classes", "Skills", "Plugins"]:
		XDB._tables.erase(t)
	XAdvance._rows = []
	check("on_back", int(XDB.rec("Actors", 181).classId) == 179 and XAdvance.rows().any(func(r): return int(r.actor) == 182))
