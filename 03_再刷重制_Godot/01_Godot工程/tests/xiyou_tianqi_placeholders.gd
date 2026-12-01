extends Node
## 天启篇启封占位角色 181～187（XTianqiPlaceholders，事项 116）专项：
## 一、记录补进 Actors 表（名字读 actor_names.json placeholders，底子抄 11 里德、备注清空），11 里德与 180 五条悟不受影响；
## 二、西游档：停用、图鉴仓库不列、XTier 不认、入队不进；
## 三、天启篇：没开放时同样停用、不进候选池、入队不进；unlock_override 开了才在天启篇不隐藏（西游档仍隐藏）；
## 四、数据表：base_line、six_dim、actor_notes 的 placeholders 段认得这七个号，且都不进 actors（核查 P2-1／P2-2）；
## 五、开关 ENABLED 关掉不认；
## 六、核查 P1-1：战斗事件（公共事件 17 水流扫 1～998）、全员学技、存档都不建／不存占位人；旧档漏存的占位行读档丢掉，关了占位模块也读得了。

const IDS := [181, 182, 183, 184, 185, 186, 187]
const NAMES := ["芙空", "咩咩子", "轮回者·里德", "勇者", "莉co", "小镇做题家", "混子"]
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


func _json(path: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


func _run() -> void:
	XMessageBox.auto = true
	XTianqiPlaceholders.unlock_override = {}
	_records()
	_xiyou()
	_tianqi()
	_data()
	_persist()
	_switch()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


func _records() -> void:
	XState.current = null
	var got := []
	var bad := []
	for id in IDS:
		var r := XDB.rec("Actors", id)
		got.append(str(r.get("name", "")))
		if not bool(r.get("_tq_placeholder", false)) or (str(r.get("note", "x")) != "" and not XTianqiDuo.own(id)) or int(r.get("id", 0)) != id or int(r.get("classId", 0)) != int(XTianqiDuo.CLASS.get(id, 11)):  # T631：芙空、咩咩子改挂自己的职业 179／180（XTianqiDuo）
			bad.append(id)
	check("records_names", got == NAMES, got)
	check("records_shape", bad.is_empty(), bad)
	check("ids", XTianqiPlaceholders.ids() == IDS, XTianqiPlaceholders.ids())
	var reid := XDB.rec("Actors", 11)
	check("template_untouched", str(reid.get("name", "")) == "里德" and str(reid.note).contains("<KyoTier:强者>") and not reid.has("_tq_placeholder"))
	check("gojo_untouched", str(XDB.rec("Actors", XGojo.ACTOR).get("name", "")) == "五条悟")
	check("tiers", IDS.map(func(id): return XTianqiPlaceholders.tier_of(id)) == ["超强者", "超强者", "超强者", "待定", "待定", "待定", "待定"])
	check("not_placeholder", not XTianqiPlaceholders.is_placeholder(180) and not XTianqiPlaceholders.hidden(11) and XTianqiPlaceholders.tier_of(11) == "")


func _hidden_all(label: String, s: XState) -> void:
	var shown := []
	for id in IDS:
		if not XImportedBalance.is_disabled_actor(id) or not XImportedBalance.is_hidden_actor(id) or XActorBook.index_ids().has(id) \
				or XTier.tier_of(id) != "" or XTianqiSkills.tier_of(id, true) != "":
			shown.append(id)
	check(label + "_hidden", shown.is_empty(), shown)
	for id in IDS:
		XTianqi._joining = XTianqi.active(s)  # 天启篇只认开局阵容和大厅招募：模拟招募入口
		s.add_actor(id)
		XTianqi._joining = false
	check(label + "_cannot_join", IDS.all(func(id): return not s.party.has(id) and not s.battle_slots.has(id)), s.party)
	s.saved_actors.assign(IDS)
	check(label + "_warehouse", XActorWarehouse.list(s, false).is_empty(), XActorWarehouse.list(s, false))
	s.saved_actors.clear()


func _xiyou() -> void:
	var s := XState.new_game_blank()
	XState.current = s
	check("xiyou_not_tianqi", not XTianqi.active(s))
	_hidden_all("xiyou", s)
	XTianqiPlaceholders.unlock_override = {181: true}
	check("xiyou_unlocked_still_hidden", XTianqiPlaceholders.hidden(181) and XImportedBalance.is_disabled_actor(181))
	XTianqiPlaceholders.unlock_override = {}
	# 全角色循环（XChangeClothes 换装目录）不列
	var listed := []
	for cat in range(0, 8):
		for d in XChangeClothes.list(cat):
			if d is Dictionary and IDS.has(int(d.get("id", 0))):
				listed.append(int(d.id))
	check("xiyou_clothes", listed.is_empty(), listed)


func _tianqi() -> void:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var lineup := [w[0], w[1], w[2]]
	var s := XTianqi.start_new_game(3, "lianyu", lineup)
	XTianqi.take_pending()
	XState.current = s
	check("tianqi_active", XTianqi.active(s))
	_hidden_all("tianqi", s)
	var pooled := []
	for key in ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]:
		var p := XTianqi.pool(key)
		for tier in p:
			for id in p[tier]:
				if IDS.has(int(id)):
					pooled.append([key, id])
	check("tianqi_not_in_pool", pooled.is_empty(), pooled)
	check("tianqi_not_created", IDS.all(func(id): return not s.actors.has(id)), s.actors.keys().filter(func(k): return IDS.has(k)))
	XTianqiPlaceholders.unlock_override = {181: true}
	check("tianqi_unlocked_shows", not XTianqiPlaceholders.hidden(181) and not XImportedBalance.is_hidden_actor(181) and XTianqiPlaceholders.hidden(182))
	XTianqiPlaceholders.unlock_override = {}
	check("tianqi_relocked", XTianqiPlaceholders.hidden(181))
	XState.current = null


func _data() -> void:
	var keys := IDS.map(func(id): return str(id))
	var base := _json("res://modes/xiyou/tianqi_data/base_line.json")
	var bp: Dictionary = base.get("placeholders", {})
	check("base_line_placeholders", [bp.get("181", {}).get("role"), bp.get("181", {}).get("speed"), bp.get("182", {}).get("speed"), bp.get("183", {}).get("role")] == ["输出", "快", "中", "均衡"]
			and ["184", "185", "186", "187"].all(func(k): return bp.get(k, {}).get("role") == "待定"))
	check("base_line_not_in_actors", not keys.any(func(k): return base.get("actors", {}).has(k)) and not base.has("pending"))
	var six := _json("res://modes/xiyou/tianqi_data/six_dim.json")
	var sp: Dictionary = six.get("placeholders", {})
	check("six_dim_placeholders", sp.get("181", {}).get("speed") == "SS" and sp.get("182", {}).get("class") == "super" and sp.get("183", {}).get("class") == "super" and keys.all(func(k): return sp.has(k)))
	check("six_dim_not_in_actors", not keys.any(func(k): return six.get("actors", {}).has(k)) and not six.has("pending"))
	check("six_dim_knights_untouched", (six.get("knights", {}) as Dictionary).keys().size() == 4)
	var notes := _json("res://modes/xiyou/tianqi_data/actor_notes.json")
	check("notes_placeholders", IDS.all(func(id): return notes.get("placeholders", {}).has(str(id)) and not notes.get("actors", {}).has(str(id))))
	var names: Dictionary = XTextFix.actor_names()
	check("names_not_in_tq_rename", IDS.all(func(id): return not names.get("names", {}).has(str(id))))


func _leaked(s: XState) -> Array:
	return IDS.filter(func(id): return s.actors.has(id))


func _leaked_race(s: XState) -> Array:
	var ra = s.race.get("actors", {}) if s.race is Dictionary else {}
	return IDS.filter(func(id): return ra is Dictionary and ra.has(str(id)))


## 核查 P1-1（含 R2）：占位人绝不进存档（西游／天启双状态 CE17、全员学技、落盘、含种族记录旧档的完整存→读→关占位→选祝福→再存→冷读链路）
func _persist() -> void:
	XSave.dir_override = OS.get_user_data_dir().path_join("test_tq_placeholders_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(XSave.dir_override)
	XYunshangOrders.path_override = XSave.dir_override.path_join(XYunshangOrders.FILE)
	# 一、西游档：公共事件 17「水流」（水泡术关联，for i=1..998）→ 零创建、种族零新增、落盘零行
	var s := XState.new_game(3, 23, [8, 9, 10])
	s.map_id = 4
	XState.current = s
	var l := XBattleLogic.new()
	l.elite_roll = 100.0
	l.setup(2, s)
	var r := XBattleEventRunner.new(l, XDB.rec("CommonEvents", 17).list)
	r.advance()
	check("ce17_no_create", _leaked(s).is_empty() and _leaked_race(s).is_empty(), [_leaked(s), _leaked_race(s)])
	# 直接取：给临时对象，不记进 actors 与 race.actors
	var tmp := s.actor(181)
	check("actor_transient", tmp != null and tmp.actor_id == 181 and not s.actors.has(181) and _leaked_race(s).is_empty())
	# 全员学技（公共事件 839 这类延期操作）：已混入的隐藏占位也不学，之后再取也不建、不学
	s.actors[181] = XActor.new().setup(181)
	s.add_actor_op({"op": "learn", "skill": 2747})
	check("actor_op_skips_hidden", not s.actors[181].skill_ids.has(2747))
	var tmp2 := s.actor(182)
	check("actor_op_no_create", not s.actors.has(182) and not tmp2.skill_ids.has(2747))
	# 模拟以前漏存进来的占位行与种族记录：存档时不落盘
	s.actor(11)
	XRace.data(s, s.actor(11))
	XRace.state(s).actors["181"] = {"race": -1, "rank": 1, "free": true, "blood": false, "legacy": []}
	var d := s.to_dict()
	check("to_dict_drops", not IDS.any(func(id): return d.actors.has(str(id)))
			and not IDS.any(func(id): return (d.race.get("actors", {}) as Dictionary).has(str(id))), d.actors.keys())
	check("save_slot", XSave.save(1))
	var disk = XSave._parse(str(XSave.read_file(XSave.path(1)).text))
	check("disk_no_rows", disk is Dictionary and not IDS.any(func(id): return disk.actors.has(str(id)))
			and not IDS.any(func(id): return (disk.get("race", {}).get("actors", {}) as Dictionary).has(str(id))))
	# 二、天启篇档：同样跑公共事件 17「水流」＋落盘，七人零创建、种族零新增、落盘零行
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var stq := XTianqi.start_new_game(3, "lianyu", [w[0], w[1], w[2]])
	XTianqi.take_pending()
	XState.current = stq
	var ltq := XBattleLogic.new()
	ltq.elite_roll = 100.0
	ltq.setup(2, stq)
	XBattleEventRunner.new(ltq, XDB.rec("CommonEvents", 17).list).advance()
	check("tianqi_ce17_no_create", _leaked(stq).is_empty() and _leaked_race(stq).is_empty(), [_leaked(stq), _leaked_race(stq)])
	check("tianqi_save_slot", XSave.save(2))
	var disk_tq = XSave._parse(str(XSave.read_file(XSave.path(2)).text))
	check("tianqi_disk_no_rows", disk_tq is Dictionary and not IDS.any(func(id): return disk_tq.actors.has(str(id)))
			and not IDS.any(func(id): return (disk_tq.get("race", {}).get("actors", {}) as Dictionary).has(str(id))))
	# 三、受影响旧档（同时带 7 个角色行与 7 条 race.actors 种族记录，真实写盘到槽位 3）：
	# 开着占位读入即清掉演员与种族记录、不登记占位装备、再存落盘零残留
	var bad := d.duplicate(true)
	if not bad.has("race") or not bad.race is Dictionary:
		bad["race"] = {"default": -1, "actors": {}}
	if not bad.race.has("actors") or not bad.race.actors is Dictionary:
		bad.race["actors"] = {}
	bad.race.default = -1
	bad.race.actors["11"] = {"race": -1, "rank": 1, "free": true, "blood": false, "legacy": []}
	var base_next_gear := int(bad.get("nextGearId", 1))
	for id in IDS:
		bad.actors[str(id)] = (bad.actors["11"] as Dictionary).duplicate(true)
		bad.race.actors[str(id)] = {"race": -1, "rank": 1, "free": true, "blood": false, "legacy": []}
	check("leaked_write_slot", XSave._write(XSave.path(3), bad))
	check("leaked_valid_on", XSave.valid_data(bad))
	check("leaked_summary_on", str(XSave.summary_dict(3).get("state", "")) == "ok", XSave.summary_dict(3))
	check("leaked_load_on", XSave.load_slot(3) and _leaked(XState.current).is_empty() and _leaked_race(XState.current).is_empty()
			and XState.current.actors.has(11) and XState.current.next_gear_id == base_next_gear)
	check("leaked_resave_on", XSave.save(4))
	var disk4 = XSave._parse(str(XSave.read_file(XSave.path(4)).text))
	check("leaked_resave_clean_on", disk4 is Dictionary and not IDS.any(func(id): return disk4.actors.has(str(id)))
			and not IDS.any(func(id): return (disk4.get("race", {}).get("actors", {}) as Dictionary).has(str(id))))
	# 四、关了占位模块（Actors 表没有 181～187）：完整「读受影响旧档 → 选开局默认种族祝福 → 再存 → 冷读」全链路通过，零报错、原有角色与种族可用
	XTianqiPlaceholders.ENABLED = false
	XDB._tables.erase("Actors")
	check("off_no_record", XDB.rec("Actors", 181).is_empty())
	check("leaked_valid_off", XSave.valid_data(bad))
	check("leaked_summary_off", str(XSave.summary_dict(3).get("state", "")) == "ok", XSave.summary_dict(3))
	check("leaked_load_off", XSave.load_slot(3) and _leaked(XState.current).is_empty() and _leaked_race(XState.current).is_empty()
			and XState.current.actors.has(11) and (XState.current.race.get("actors", {}) as Dictionary).has("11"))
	check("off_race_set_default", XRace.set_default(XState.current, 2)
			and _leaked(XState.current).is_empty() and _leaked_race(XState.current).is_empty()
			and int(XRace.data(XState.current, XState.current.actor(11)).race) == 2)
	check("off_resave_after_race", XSave.save(5))
	var disk5 = XSave._parse(str(XSave.read_file(XSave.path(5)).text))
	check("off_resave_clean", disk5 is Dictionary and not IDS.any(func(id): return disk5.actors.has(str(id)))
			and not IDS.any(func(id): return (disk5.get("race", {}).get("actors", {}) as Dictionary).has(str(id))))
	XState.current = null
	check("off_cold_reload", XSave.load_slot(5) and _leaked(XState.current).is_empty() and _leaked_race(XState.current).is_empty()
			and XState.current.actors.has(11) and int(XRace.data(XState.current, XState.current.actor(11)).race) == 2
			and XRace.default_race(XState.current) == 2)
	var bad_corrupt := d.duplicate(true)
	bad_corrupt.actors["181"] = "corrupt"
	check("leaked_corrupt_rejected_off", not XSave.valid_data(bad_corrupt))
	XTianqiPlaceholders.ENABLED = true
	XDB._tables.erase("Actors")
	check("on_record_back", str(XDB.rec("Actors", 181).get("name", "")) == "芙空")
	XState.current = null
	XSave.dir_override = ""
	XYunshangOrders.path_override = ""


func _switch() -> void:
	XTianqiPlaceholders.ENABLED = false
	check("off_not_placeholder", not XTianqiPlaceholders.is_placeholder(181) and not XTianqiPlaceholders.hidden(181) and XTianqiPlaceholders.ids().is_empty())
	XTianqiPlaceholders.ENABLED = true
