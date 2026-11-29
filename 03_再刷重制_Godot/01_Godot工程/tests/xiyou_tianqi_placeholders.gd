extends Node
## 天启篇启封占位角色 181～187（XTianqiPlaceholders，事项 116）专项：
## 一、记录补进 Actors 表（名字读 actor_names.json placeholders，底子抄 11 里德、备注清空），11 里德与 180 五条悟不受影响；
## 二、西游档：停用、图鉴仓库不列、XTier 不认、入队不进；
## 三、天启篇：没开放时同样停用、不进候选池、入队不进；unlock_override 开了才在天启篇不隐藏（西游档仍隐藏）；
## 四、数据表：base_line actors／pending、six_dim actors／pending、actor_notes placeholders 都认得这七个号；
## 五、开关 ENABLED 关掉不认。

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
		if not bool(r.get("_tq_placeholder", false)) or str(r.get("note", "x")) != "" or int(r.get("id", 0)) != id or int(r.get("classId", 0)) != 11:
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
	var base := _json("res://modes/xiyou/tianqi_data/base_line.json")
	var ba: Dictionary = base.get("actors", {})
	var bp: Dictionary = base.get("pending", {})
	check("base_line_actors", [ba.get("181", {}).get("role"), ba.get("181", {}).get("speed"), ba.get("182", {}).get("speed"), ba.get("183", {}).get("role")] == ["输出", "快", "中", "均衡"])
	check("base_line_pending", ["184", "185", "186", "187"].all(func(k): return bp.get(k, {}).get("role") == "待定") and not ["184", "185", "186", "187"].any(func(k): return ba.has(k)))
	var six := _json("res://modes/xiyou/tianqi_data/six_dim.json")
	check("six_dim_actors", six.get("actors", {}).get("181", {}).get("speed") == "SS" and six.get("actors", {}).get("182", {}).get("class") == "super")
	check("six_dim_pending", ["183", "184", "185", "186", "187"].all(func(k): return six.get("pending", {}).has(k)) and six.get("pending", {}).get("183", {}).get("class") == "super")
	check("six_dim_knights_untouched", (six.get("knights", {}) as Dictionary).keys().size() == 4)
	var notes := _json("res://modes/xiyou/tianqi_data/actor_notes.json")
	check("notes_placeholders", IDS.all(func(id): return notes.get("placeholders", {}).has(str(id)) and not notes.get("actors", {}).has(str(id))))
	var names: Dictionary = XTextFix.actor_names()
	check("names_not_in_tq_rename", IDS.all(func(id): return not names.get("names", {}).has(str(id))))


func _switch() -> void:
	XTianqiPlaceholders.ENABLED = false
	check("off_not_placeholder", not XTianqiPlaceholders.is_placeholder(181) and not XTianqiPlaceholders.hidden(181) and XTianqiPlaceholders.ids().is_empty())
	XTianqiPlaceholders.ENABLED = true
