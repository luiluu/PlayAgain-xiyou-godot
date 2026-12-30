extends Node
## 工具（不是专项）：T979 整库取字。把一档里画得出来的字逐行写成 TSV（来源｜字），给旧词残留扫描和西游档改前改后逐字节比对用。
##   godot --headless --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t979_text_dump.tscn -- --out=<文件> [--west] [--part=0/2]
## --part＝按编号切成几份，几份能同时跑，拼起来就是整份
## 启封档取的是过了 XStatText 的字（画出来的样子）；西游档那层原样返回。
const TestEnv = preload("res://tests/xiyou_test_env.gd")
var _f: FileAccess


func _ready() -> void:
	_run.call_deferred()


func _put(key: String, text: String) -> void:
	for ln in text.split("\n"):
		if ln.strip_edges() != "":
			_f.store_line(key + "\t" + XStatText.show(ln.strip_edges()))


func _run() -> void:
	var out := ""
	var west := false
	var part := [0, 1]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
		elif arg == "--west":
			west = true
		elif arg.begins_with("--part="):
			part = Array(arg.substr(7).split("/")).map(func(x): return int(x))
	if out == "":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t979_text_dump")
	XUiSkin.FORCE = not west
	_f = FileAccess.open(out, FileAccess.WRITE)
	var lineup := [1, 8, 20, 52, 97]
	if west:
		XState.current = XState.new_game_blank()
		XState.current.party.assign(lineup)
	else:
		XState.current = XTianqi.start_new_game(3, "zhengdao", lineup)
		XTianqi.take_pending()
	var s := XState.current
	for id in lineup:
		s.actor(id).level = 90
		s.actor(id).recover_all()
	XHelpCard.cost_actor = s.actor(1)
	XHelpCard.scene_actor = s.actor(1)
	for tb in [["Skills", "skill"], ["Items", "item"], ["Weapons", "weapon"], ["Armors", "armor"]]:
		for rec in XDB.table(tb[0]):
			if not (rec is Dictionary) or rec.is_empty() or str(rec.get("name", "")) == "" or int(rec.id) % int(part[1]) != int(part[0]):
				continue
			rec = XDB.rec(tb[0], int(rec.id))   # 游戏里都走 rec，启封的显示视图挂在这
			var key := "%s:%d" % [tb[0], int(rec.id)]
			var rows := XHelpCard.content(rec, tb[1], false, 300.0)
			_put(key + ":card", "\n".join(rows.map(func(r): return str(r[0]))))
			if not west:
				_walk(key + ":skin", XHelpCard.skin_card_data(rows, rec))
	if int(part[0]) == 0:
		_rest(s, west)
	_f.close()
	print("DUMP_OK ", out)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)


## 状态、角色、词条、属性名
func _rest(s: XState, west: bool) -> void:
	for st in XDB.table("States"):
		if st is Dictionary and str(st.get("name", "")) != "":
			st = XDB.rec("States", int(st.id))
			_put("States:%d:name" % int(st.id), str(st.name))
			_put("States:%d:desc" % int(st.id), XPartyStatusPanel.description(st))
			if not west:
				_put("States:%d:tip" % int(st.id), XTianqiStateTip.effect_text(st))
	for i in range(1, 260):
		var a := s.actor(i) if not XDB.rec("Actors", i).is_empty() else null
		if a == null:
			continue
		_put("Actors:%d:profile" % i, str(XDB.rec("Actors", i).get("profile", "")))
		_put("Actors:%d:notes" % i, "\n".join(XTianqiActorNotes.lines_of(i).map(func(x): return str(x))))
		_put("Actors:%d:bonus" % i, "\n".join(XStatusPage.global_bonuses(a).map(func(x): return str(x[0]))))
		_walk("Actors:%d:guide" % i, XGuide.detail_rows(s, a))
	if not west:
		for row in XTianqiAffixText.data().get("affixes", []):
			var k := str(row.get("key", ""))
			for t in [1, 2, 3, 4]:
				_put("Affix:%s:%d" % [k, t], XTianqiAffixText.line(k, t, "normal") + "\n" + XTianqiAffixText.detail(k, t, "normal"))
	for q in XGearQuery.PARAMS + XMenu.PARAM_NAMES + XSideStatus.PARAM_NAMES + XBossStatus.LABELS:
		_put("Labels", q)


func _walk(key: String, v) -> void:
	if v is String:
		_put(key, v)
	elif v is Array:
		for x in v:
			_walk(key, x)
	elif v is Dictionary:
		for k in v:
			_walk(key, v[k])
