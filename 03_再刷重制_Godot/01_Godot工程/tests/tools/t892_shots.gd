extends Node
## 工具（不是专项）：T892 返修实机截图（1280×720 与手机横屏 2340×1080）。
## 覆盖：异化工坊四页（＋异化图鉴）、装备页与 Y 展开（P3-1／P3-4）、熔炼与兑换失败（P2-2）、七印祭坛、商店、选项页、全灭画面（P2-3）。
## 用法：占槽.py --label T892 -- perl -e "alarm 600; exec @ARGV" -- 03_再刷重制_Godot/07_开发环境/godot --audio-driver Dummy --path 03_再刷重制_Godot/01_Godot工程 res://tests/tools/t892_shots.tscn -- --out=<目录>
const TestEnv = preload("res://tests/xiyou_test_env.gd")
var out_dir := ""
var only := ""
var reforge_iid := ""
var absorb_mat_iid := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--only="):
			only = arg.substr(7)
	_run.call_deferred()


func _frames(n := 8) -> void:
	for i in range(n):
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.88)
	print("SHOT ", name)


func _win(w: int, h: int) -> void:
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT if w * 9 != h * 16 else Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = Vector2i(w, h)
	DisplayServer.window_set_size(Vector2i(w, h))
	await get_tree().create_timer(0.45).timeout
	await _frames(10)


func _tq_state() -> XState:
	var s := XState.new_game_blank()
	s.flags["tianqi"] = {"rules": 1, "difficulty": "jianxian", "line": "plague"}
	s.party = [2, 10, 14, 21]
	for aid in s.party:
		var a := s.actor(aid)
		a.change_level(80)
		a.recover_all()
	s.gold = 20000000
	s.gain_item(XAlienation.stone_id(), 5)
	for wid in [1, 2, 3, 50]:
		s.gain_gear("weapon", wid, 1)
	for aid2 in [52, 53]:
		s.gain_gear("armor", aid2, 1)
	var alien_eq: Dictionary = XTianqiAlienGear.create(s, "armor", 52, "plague", "huaxing", "mimic").get("ok", {})
	if not alien_eq.is_empty():
		s.gear.append(alien_eq)
	XTianqiAlienGear.add_core(s, "plague", "insulation", "shigu", "test")
	# 找一把角色 2 能穿的传说以上非专属武器（优先 4 阶，其次任意阶），带 3 条词条（含 final_damage + recast），
	# 同时覆盖装备页列表／Y 展开（P3-1／P3-4）、重铸页多词条演示与武器词条吸取页填满
	var a0 := s.actor(2)
	var wid := 0
	var best_score := -1
	for r in XDB.table("Weapons"):
		if r is Dictionary and str(r.get("name", "")) != "":
			var nm := str(r.get("name", ""))
			if nm.contains("测试"):
				continue
			var tpl := XGear.template("weapon", int(r.id))
			if XEquipment.is_exclusive(tpl):
				continue
			var g := XQuality.grade(tpl)
			if g < 4:
				continue
			var fits := XEquipment.fits(a0, 0, tpl)
			var tier := XTianqiAffixRoll.tier_of(tpl)
			var sc := (1000 if fits else 0) + tier * 100 + g * 10
			if sc > best_score:
				best_score = sc
				wid = int(r.id)
	if wid > 0:
		var it := XGear.create("weapon", wid, s)
		var t := XTianqiWeaponAbsorb.tier_of(it)
		XTianqiAffixRoll.set_affixes(it, [
			{"key": "atk", "tier": t, "grade": "normal", "extra": {}},
			{"key": "final_damage", "tier": t, "grade": "fine", "extra": {}},
			{"key": "recast", "tier": t, "grade": "perfect", "extra": {}},
		])
		s.register_gear(it)
		s.gear.append(it)
		reforge_iid = str(it.get("instanceId", ""))
		var mat := XGear.create("weapon", wid, s)
		XTianqiAffixRoll.set_affixes(mat, [
			{"key": "agi", "tier": t, "grade": "perfect", "extra": {}},
			{"key": "crit_damage", "tier": t, "grade": "fine", "extra": {}},
		])
		s.register_gear(mat)
		s.gear.append(mat)
		absorb_mat_iid = str(mat.get("instanceId", ""))
	s.actor(2).learn_skill(331)
	s.set_variable(20, 32)
	XEnemyBook.add(s, 1)
	XEnemyBook.add(s, 2)
	XEnemyBook.add(s, 10)
	XState.current = s
	return s


func _shot_workshop(tag: String) -> void:
	XAlienWorkshop.selected = ""
	var ws := XAlienWorkshop.new()
	ws.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ws)
	await _frames(8)
	await _shot(tag + "_ws1_equip")
	for pair in [["异化核", "_ws2_core"], ["装备重铸", "_ws3_reforge"], ["武器词条吸取", "_ws4_absorb"], ["异化图鉴", "_ws5_codex"]]:
		for i in ws.skin_tabs.size():
			if str(ws.skin_tabs[i][0]).begins_with(pair[0]):
				ws.skin_tab = i
				ws._skin_tab_name = str(ws.skin_tabs[i][0])
				if pair[0] == "装备重铸" and reforge_iid != "":
					ws.cfg_vals["reforge"] = reforge_iid
				if pair[0] == "武器词条吸取" and reforge_iid != "":
					ws.cfg_vals["absorb"] = reforge_iid
					ws.cfg_vals["absorb_slot"] = 0
					if absorb_mat_iid != "":
						ws.cfg_vals["absorb_mat"] = absorb_mat_iid
				ws.render(true)
				await _frames(8)
				await _shot(tag + pair[1])
				break
	ws.queue_free()
	await _frames(3)


func _shot_equip(tag: String) -> void:
	# 临时给角色 2 装上同款基础武器（使「变化」精简为无变化，一屏即可完整展示词条与 Y 展开完整规则）
	var s := XState.current
	var a0 := s.actor(2)
	var old_w = a0.equips[0] if a0.equips.size() > 0 else null
	var base_w := {}
	for e in s.gear:
		if str(e.get("instanceId", "")) == reforge_iid:
			base_w = XGear.create("weapon", int(e.get("base", 0)), s)
			break
	if not base_w.is_empty() and a0.equips.size() > 0:
		a0.equips[0] = base_w
		a0.param_mark_dirty()
	var page := XEquipScene.new()
	page.actor_index = 0
	add_child(page)
	await _frames(6)
	page._slot = 0
	page._mode = "item"
	page._cand_rev += 1
	var cands := page.candidates()
	var pick := 0
	for i in cands.size():
		if str(cands[i].get("instanceId", "")) == reforge_iid:
			pick = i
			break
	page._item_index = pick
	page._refresh()
	await _frames(6)
	await _shot(tag + "_equip_list")
	if page.skin != null and page.skin.card != null:
		page.skin.card.set_expanded(true)
		await _frames(6)
		page.skin.card.scroll_by(9999.0)
		await _frames(4)
		await _shot(tag + "_equip_y")
	page.queue_free()
	if a0.equips.size() > 0:
		a0.equips[0] = old_w
		a0.param_mark_dirty()
	await _frames(3)


func _shot_qiyin_fails(tag: String) -> void:
	var names: Dictionary = XTianqiQiyinEquip.data().names
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	XUiSkin.menu_backdrop(host)
	add_child(host)
	for pair in [["_qiyin_melt_fail", str(names.get("fail_melt", names.fail_other))], ["_qiyin_exch_fail", str(names.get("fail_exchange", names.fail_other))]]:
		var dlg := XSkinConfirm.open(host, {"title": "七印祭坛", "body": pair[1], "buttons": ["确定"], "danger": false})
		await _frames(6)
		await _shot(tag + pair[0])
		dlg.queue_free()
		await _frames(2)
	host.queue_free()
	await _frames(3)


func _shot_altar(tag: String, s: XState) -> void:
	var opts := XTianqiQiyin.altar_options(s)
	var page := XTianqiSkinAltar.new()
	page.setup(s, opts)
	add_child(page)
	await _frames(8)
	await _shot(tag + "_altar")
	page.queue_free()
	await _frames(3)


func _shot_shop(tag: String) -> void:
	var s := XState.current
	var old_gold := s.gold
	s.gold = 10  # 让商品呈现「精魂不足」并禁用
	var shop := XShop.new()
	shop.setup([[0, 1, 0, 0], [1, 1, 0, 0]], false, "")
	add_child(shop)
	await _frames(6)
	await _shot(tag + "_shop")
	shop.queue_free()
	s.gold = old_gold
	await _frames(3)


func _shot_options(tag: String) -> void:
	var opt := XOptionsScene.new()
	add_child(opt)
	await _frames(8)
	await _shot(tag + "_options")
	opt.queue_free()
	await _frames(3)


func _shot_gameover(tag: String) -> void:
	var go := XGameOverScreen.new()
	go.summary = ["瘟疫之路 · 第 12 层", "敌方：疫土先锋"]
	add_child(go)
	for i in range(40):
		await get_tree().physics_frame
		await get_tree().process_frame
	await _shot(tag + "_gameover")
	go.queue_free()
	await _frames(3)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t892_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	var s := _tq_state()
	for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
		XUiSkin.touch_override = v[3]
		await _win(v[1], v[2])
		if only == "ws":
			await _shot_workshop(v[0])
			continue
		if only == "equip":
			await _shot_equip(v[0])
			continue
		await _shot_workshop(v[0])
		await _shot_equip(v[0])
		await _shot_qiyin_fails(v[0])
		await _shot_altar(v[0], s)
		await _shot_shop(v[0])
		await _shot_options(v[0])
		await _shot_gameover(v[0])
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
