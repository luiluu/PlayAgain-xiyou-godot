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
	# 1. 全表 XHelpCard.content + skin_card_data（全部 Skills/Items/Weapons/Armors，P3-3 覆盖全表）
	var card_count := 0
	var tables := [["Skills", "skill"], ["Items", "item"], ["Weapons", "weapon"], ["Armors", "armor"]]
	for tb in tables:
		var tname := str(tb[0])
		var kind := str(tb[1])
		var h := HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		var n_rows := 0
		for rec in XDB.table(tname):
			if not (rec is Dictionary) or rec.is_empty():
				continue
			var rid := int(rec.get("id", 0))
			if rid <= 0:
				continue
			XHelpCard.cost_actor = s.actor(1)
			XHelpCard.scene_actor = s.actor(1)
			var rows := XHelpCard.content(rec, kind, false, 300.0)
			var scd := XHelpCard.skin_card_data(rows, rec)
			var secs := []
			for sec in scd.get("sections", []):
				secs.append([str(sec.get("title", "")), sec.get("cells", []), sec.get("rows", []).map(func(x): return str(x.get("text", "")))])
			var line := JSON.stringify([rid, _row_texts(rows), secs]) + "\n"
			h.update(line.to_utf8_buffer())
			n_rows += 1
		snap["table_" + tname] = {"count": n_rows, "sha256": h.finish().hex_encode()}
		card_count += n_rows
	snap["total_cards"] = card_count

	# 2. 全部 7 名角色的 XStatusPage + XGuide
	var actors_snap := {}
	for aid in s.party:
		var a := s.actor(aid)
		var rops := XStatusPage._resist_ops(a)
		var rtexts := []
		for op in rops:
			if op is Array and op.size() > 1:
				rtexts.append(str(op[1]))
		var pops := XStatusPage.page_ops(a, 1)
		var ptexts := []
		for op in pops:
			if op is Array and op.size() > 1:
				ptexts.append(str(op[1]))
		actors_snap[str(aid)] = {
			"global_bonuses": XStatusPage.global_bonuses(a),
			"resist": rtexts,
			"page1": ptexts,
			"guide": XGuide.detail_rows(s, a),
		}
	snap["actors"] = actors_snap

	# 3. 整张 States 表
	var sh := HashingContext.new()
	sh.start(HashingContext.HASH_SHA256)
	var st_n := 0
	for rec in XDB.table("States"):
		if rec is Dictionary and not rec.is_empty() and int(rec.get("id", 0)) > 0:
			sh.update((JSON.stringify([int(rec.id), str(rec.get("name", "")), str(rec.get("note", ""))]) + "\n").to_utf8_buffer())
			st_n += 1
	snap["states"] = {"count": st_n, "sha256": sh.finish().hex_encode()}

	# 4. 首领状态面板（P2-8 兜底说明）、异化工坊（西游档节点树）、深渊商人
	var dummy_enemy := XEnemy.new()
	dummy_enemy.setup(1, 0)
	dummy_enemy.state_ids.append(2)  # 无文字说明的状态，用于核 P2-8
	snap["boss_status_entries"] = XBossStatus.entries(dummy_enemy)
	snap["abyss_err"] = str(XAbyssMerchant.draw(s, 99))
	var ar := XAlienation.create(s, "a", 52, "boss", "mimic")
	if ar.has("ok"):
		s.gear.append(ar.ok)
	XAlienWorkshop.selected = ""
	var ws := XAlienWorkshop.new()
	snap["alien_workshop_west"] = XAlienWorkshop.flatten(ws.build())
	ws.free()

	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(snap, "  "))
	f.close()
	print("WEST_SNAP_OK ", out_path)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
