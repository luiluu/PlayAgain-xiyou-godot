extends Node
## T958 实机截图脚本（静默运行，1280×720）：
##   godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t958_shots.tscn -- --out=<目录>
## 产 5 张图：掉落结算详单、背包＋装备卡、装备页换装对比（本人亮）、装备页换装对比（别人灰）、深渊商人珍藏。

const TestEnv := preload("res://tests/xiyou_test_env.gd")
const T := preload("res://modes/xiyou/core/tianqi_affix_table.gd")

var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _frames(n := 8) -> void:
	for i in range(n):
		await get_tree().process_frame


func _save(fname: String) -> void:
	for n in get_tree().root.get_children():
		if n is XToast:
			n.queue_free()
	await _frames(6)
	RenderingServer.force_draw(false)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var p := out_dir.path_join(fname)
	var err := get_viewport().get_texture().get_image().save_png(p)
	print("SHOT ", fname, " err=", err)


func _make_state() -> XState:
	TestEnv.isolate("t958_shots")
	var s := XTianqi.start_new_game(3, "zhengdao", [21, 14, 55])
	XTianqi.take_pending()
	s.orb_seed = 958123
	s.set_variable(20, 31)
	s.party.clear()
	s.battle_slots = [0, 0, 0, 0, 0]
	var ids := [21, 14, 55]
	for i in ids.size():
		XTianqi._joining = true
		s.add_actor(ids[i])
		XTianqi._joining = false
		s.battle_slots[i] = ids[i]
		s.actor(ids[i])._lv = 80
		s.actor(ids[i]).recover_all()
	s.rearrange_actors()
	s.map_id = 0
	XState.current = s
	return s


func _make_exc_sword(s: XState, key: String, src: String) -> Dictionary:
	var item := XGear.create("weapon", 1415, s)  # 格拉墨,神怒宝剑（60 级不朽剑，玛莎和关羽都能装）
	var base_cands := XTianqiAffixRoll.layer_candidates(item, "base")
	var sp_cands := XTianqiAffixRoll.layer_candidates(item, "special")
	var list := []
	if not sp_cands.is_empty():
		list.append({"key": str(sp_cands[0]), "tier": 3, "grade": "fine", "extra": {}})
	for i in mini(4, base_cands.size()):
		list.append({"key": str(base_cands[i]), "tier": 3, "grade": "normal", "extra": {}})
	XTianqiAffixRoll.set_affixes(item, list)
	XTianqiWeakAffix.ensure_exclusive(item, key)
	s.register_gear(item, src)
	s.gear.append(item)
	return item


func _make_plain_sword(s: XState, src: String) -> Dictionary:
	var item := XGear.create("weapon", 1415, s)
	var base_cands := XTianqiAffixRoll.layer_candidates(item, "base")
	var list := []
	for i in mini(5, base_cands.size()):
		list.append({"key": str(base_cands[i]), "tier": 3, "grade": "normal", "extra": {}})
	XTianqiAffixRoll.set_affixes(item, list)
	s.register_gear(item, src)
	return item


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	XMessageBox.auto = true
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.size = Vector2i(1280, 720)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await _frames(8)

	var s := _make_state()
	var a21: XActor = s.actor(21)  # 玛莎
	var a14: XActor = s.actor(14)  # 关羽
	var sw_exc := _make_exc_sword(s, "w21", "shot|exc")
	var sw_plain_bag := _make_plain_sword(s, "shot|pbag")
	s.gear.append(sw_plain_bag)
	var sw_plain_21 := _make_plain_sword(s, "shot|p21")
	var sw_plain_14 := _make_plain_sword(s, "shot|p14")
	a21.equips[0] = sw_plain_21
	a14.equips[0] = sw_plain_14
	a21.refresh_passive()
	a14.refresh_passive()

	# 1) 掉落提示：战斗胜利结算页（展开详单，显示刚掉出的带专属词条武器）
	var snaps := {}
	for m in s.battle_members():
		snaps[m] = {"level": m.level, "exp": m.exp_total}
	var vs := XVictoryScreen.new()
	var rewards := {
		"exp": 12800,
		"gold": 46500,
		"drops": [
			{"kind": 2, "id": 1415, "weak_key": "w21"},
			{"kind": 2, "id": 1859, "weak_key": "w55"},
			{"kind": 2, "id": 1422},
		],
	}
	vs.setup(rewards, snaps, s.battle_members(), false, {"boss": true})
	add_child(vs)
	await _frames(8)
	vs._elapsed = 5.0
	if vs._skin != null and vs._skin.has_method("open_detail"):
		vs._skin.open_detail(true)
	await _frames(6)
	await _save("01_drop_victory.png")
	vs.queue_free()
	await _frames(3)

	# 2) 背包页：左侧列表带「专属·」标注，右侧装备卡显示亮色「御风术（仅玛莎生效）」
	var bag := XItemScene.new()
	add_child(bag)
	await _frames(6)
	bag._cat = 2  # 武器分类
	bag._mode = "list"
	bag._refresh()
	await _frames(4)
	var entries := bag.entries()
	for idx in entries.size():
		if is_same(entries[idx].rec, sw_exc):
			bag._index = idx
			break
	bag._refresh()
	await _frames(6)
	await _save("02_bag_card.png")
	bag.queue_free()
	await _frames(3)

	# 3) 装备页换装对比（本人：玛莎，专属词条变化＋装备卡均为亮色）
	var eq1 := XEquipScene.new()
	add_child(eq1)
	await _frames(6)
	eq1.actor_index = 0  # 玛莎
	eq1._slot = 0
	eq1._mode = "item"
	eq1._cand_rev += 1
	eq1._refresh()
	await _frames(4)
	var cands1: Array = eq1.candidates()
	for idx in cands1.size():
		if cands1[idx] is Dictionary and is_same(cands1[idx], sw_exc):
			eq1._item_index = idx
			break
	eq1._refresh()
	await _frames(6)
	await _save("03_equip_owner_bright.png")
	eq1.queue_free()
	await _frames(3)

	# 4) 装备页换装对比（非本人：关羽，专属词条变化＋装备卡均为灰色并写明仅玛莎生效）
	var eq2 := XEquipScene.new()
	add_child(eq2)
	await _frames(6)
	eq2.actor_index = 1  # 关羽
	eq2._slot = 0
	eq2._mode = "item"
	eq2._cand_rev += 1
	eq2._refresh()
	await _frames(4)
	var cands2: Array = eq2.candidates()
	for idx in cands2.size():
		if cands2[idx] is Dictionary and is_same(cands2[idx], sw_exc):
			eq2._item_index = idx
			break
	eq2._refresh()
	await _frames(6)
	await _save("04_equip_other_gray.png")
	eq2.queue_free()
	await _frames(3)

	# 5) 深渊商人「珍藏」武器页：列出队里玛莎、橙的专属（60 点，与普通传说同价）
	s.map_id = 184
	XAbyssMerchant.on_map_setup(s, 0, 184)
	var cur = XAbyssMerchant.run(s)
	var who := XAbyssMerchant.identity(s, 0)
	cur.claimed = true
	cur.appeared = true
	cur.identity = who
	cur.pool = (XAbyssMerchant.route(184).get("pool", []) as Array).duplicate(true)
	XAbyssMerchant.ledger(s).balances[XAbyssMerchant.ledger_key(str(who.key))] = 180
	var mp := XMerchant29Page.new()
	add_child(mp)
	await _frames(6)
	mp._collection("武器")
	await _frames(6)
	await _save("05_merchant_collection.png")
	mp.queue_free()
	await _frames(2)

	print("T958_SHOTS_DONE")
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
