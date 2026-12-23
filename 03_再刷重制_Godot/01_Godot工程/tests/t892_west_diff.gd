extends Node
## T892 西游档文字零差异快照工具：采集西游档下所有被 T892 触及的共用模块的文字输出，
## 用于改前（0158b4641）与改后（HEAD）逐条比对，确保西游档零差异。
const TestEnv = preload("res://tests/xiyou_test_env.gd")
var out_path := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_path = arg.substr(6)
	_run.call_deferred()


func _row_texts(rows: Array) -> Array:
	var out := []
	for r in rows:
		if r is Array and not r.is_empty():
			out.append(str(r[0]))
		else:
			out.append(str(r))
	return out


func _run() -> void:
	if out_path == "":
		print("SKIP 未指定 --out")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t892_west_diff")
	XUiSkin.FORCE = false
	var s := XState.new_game_blank()
	s.party = [1, 2, 167, 171, 172, 173, 174]
	for aid in s.party:
		var a := s.actor(aid)
		a.level = 80
		a.recover_all()
	s.gold = 500000
	XState.current = s
	assert(not XTianqi.active(s), "must be west save")

	var snap := {}
	# 1. XHelpCard.content + skin_card_data（技能/武器/防具/物品）
	var help_skills := {}
	var card_titles := {}
	for sid in [331, 9973, 4940, 10539, 1232, 10122, 10171, 10205, 10242, 10250, 10270, 10292, 10293, 10321, 10337]:
		var sk := XDB.rec("Skills", sid)
		if sk.is_empty():
			continue
		XHelpCard.cost_actor = s.actor(167) if sid == 10122 else s.actor(172) if sid == 10242 else s.actor(173) if sid == 10250 else s.actor(174) if sid == 10270 else s.actor(1)
		XHelpCard.scene_actor = XHelpCard.cost_actor
		var rows := XHelpCard.content(sk, "skill", false, 300.0)
		help_skills[str(sid)] = _row_texts(rows)
		var scd := XHelpCard.skin_card_data(rows, sk)
		var secs := []
		for sec in scd.get("sections", []):
			secs.append([str(sec.get("title", "")), sec.get("cells", []), sec.get("rows", []).map(func(x): return str(x.get("text", "")))])
		card_titles[str(sid)] = secs
	snap["help_skills"] = help_skills
	snap["help_card_sections"] = card_titles

	var help_gear := {}
	for gid in [["weapon", 1], ["weapon", 50], ["armor", 52], ["armor", 4520]]:
		var g := XGear.template(gid[0], gid[1])
		if not g.is_empty():
			help_gear["%s:%d" % [gid[0], gid[1]]] = _row_texts(XHelpCard.content(g, gid[0], false, 300.0))
	snap["help_gear"] = help_gear

	# 2. XStatusPage（西游档加成与抗性）
	var a0 := s.actor(1)
	snap["status_global_bonuses"] = XStatusPage.global_bonuses(a0)
	var rops := XStatusPage._resist_ops(a0)
	var rtexts := []
	for op in rops:
		if op is Array and op.size() > 1:
			rtexts.append(str(op[1]))
	snap["status_resistance_texts"] = rtexts

	# 3. XGuide / XAbyssMerchant / States(502,996) / XStatusPage.page_ops
	snap["guide_detail"] = XGuide.detail_rows(s, a0)
	snap["abyss_err"] = str(XAbyssMerchant.draw(s, 99))
	snap["state_502"] = str(XDB.rec("States", 502).get("note", ""))
	snap["state_996"] = str(XDB.rec("States", 996).get("note", ""))
	var pops := XStatusPage.page_ops(a0, 1)
	var ptexts := []
	for op in pops:
		if op is Array and op.size() > 1:
			ptexts.append(str(op[1]))
	snap["status_page1_texts"] = ptexts

	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(snap, "  "))
	f.close()
	print("WEST_SNAP_OK ", out_path)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
