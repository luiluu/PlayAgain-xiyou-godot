extends Node
## T1010 专项：启封镶嵌图鉴直读 XTianqiRunewords 唯一真源
## - 启封档图鉴列出全部 36 条（武器 21、防具 15），不混入原版 192 条纯外观；
## - 36 条逐条按图鉴画出的名字、部位、材料顺序真实镶嵌（XGearUpgrade.apply_effects），条条能成且等于目标配方；
## - 武器验证多小类均可成，防具验证 armor_etypes 内可成、表外（如法宝/护符）不成；
## - 名字、档位、效果、部位、底注与 XTianqiRunewords 对齐，新皮肤 inlay_info 与旧画布 status_ops 一致且无禁词；
## - 西游档与 XTianqiRunewords.ENABLED = false 回退原版 117 武器＋115 防具；
## - 带 -- --out=<目录> 且有窗口时截两种屏幕（16:9 800×450、20:9 1000×450）各一张。
const TestEnv = preload("res://tests/xiyou_test_env.gd")

var results: Array = []
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(900))
	return ok


func frames(n := 2) -> void:
	for _i in range(n):
		await get_tree().process_frame


func windowed() -> bool:
	return out_dir != "" and DisplayServer.get_name() != "headless"


func shot(name: String, sz: Vector2i) -> void:
	if not windowed():
		return
	var win := get_window()
	var old := win.size
	win.size = sz
	await frames(12)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := get_viewport().get_texture().get_image()
	check("shot_size_" + name, img.get_size() == sz, [img.get_size(), sz])
	check("shot_save_" + name, img.save_png(out_dir.path_join(name + ".png")) == OK)
	win.size = old
	await frames(4)


func _tianqi_state(floor_num := 30) -> XState:
	var s := XState.new_game_blank()
	s.party.clear()
	for id in [1, 8, 9, 10]:
		s.add_actor(id)
	s.flags["tianqi"] = {"rules": 1, "difficulty": "jianxian"}
	s.set_variable(20, floor_num)
	XState.current = s
	return s


func _find_weapon(s: XState, wtype_id: int) -> Dictionary:
	for rec in XDB.table("Weapons"):
		if rec is Dictionary and int(rec.get("wtypeId", 0)) == wtype_id:
			var g := XGear.create("weapon", int(rec.id), s)
			g.upgradeSlots = 6
			g.originalUpgradeSlots = 6
			return g
	return {}


func _find_armor(s: XState, etype_id: int) -> Dictionary:
	for rec in XDB.table("Armors"):
		if rec is Dictionary and int(rec.get("atypeId", 0)) > 0 and int(rec.get("etypeId", 0)) == etype_id:
			var g := XGear.create("armor", int(rec.id), s)
			g.upgradeSlots = 6
			g.originalUpgradeSlots = 6
			return g
	return {}


func _find_item_by_name(item_name: String) -> int:
	for rec in XDB.table("Items"):
		if rec is Dictionary and str(rec.get("name", "")) == item_name:
			return int(rec.id)
	return 0


func _flat_effects(info: Dictionary) -> String:
	var out := ""
	for sp in info.get("effects", []):
		for part in sp:
			out += str(part[0])
	return out


func _run() -> void:
	TestEnv.isolate("xiyou_t1010_inlay_book")
	get_viewport().gui_disable_input = windowed()

	var s := _tianqi_state(30)
	var lists := XInlayBook.recipes()
	var weapons: Array = lists[0]
	var armors: Array = lists[1]
	check("tq_count_36", weapons.size() == 21 and armors.size() == 15 and weapons.size() + armors.size() == 36, [weapons.size(), armors.size()])

	# 与 XTianqiRunewords.all_recipes() 严格同一集合
	var book_ids := []
	for k in 2:
		for r in lists[k]:
			book_ids.append(int(r.get("id", 0)))
	var core_ids := XTianqiRunewords.all_recipes().map(func(r): return int(r.get("id", 0)))
	book_ids.sort()
	core_ids.sort()
	check("tq_ids_match_core", book_ids == core_ids, [book_ids.size(), core_ids.size()])

	# 逐条从图鉴实际显示（inlay_info.orbs 名字＋types＋effects＋status_ops）真镶一遍，36 条条条能成
	var sys_etypes: Array = XDB.system().get("equipTypes", [])
	var bad_words := ["不可驱散", "异常状态", "负面状态", "最大法力", "攻击次数", "再释放", "攻速", "光耀"]
	var craft_fails := []
	var text_fails := []
	var orb_name_map := {}
	for k in 2:
		for i in lists[k].size():
			var r: Dictionary = lists[k][i]
			var rid := int(r.get("id", 0))
			var rname := str(r.get("name", ""))
			var info := XSkinBookPage.inlay_info(r, k)
			var ops := XInlayBook.status_ops(r, k)
			# 校验部位文字与可镶部位
			var types: Array = info.get("types", [])
			var g := {}
			if k == 0:
				if types != ["任意武器"]:
					text_fails.append([rname, "bad_weapon_types", types])
				# 轮换不同武器小类（匕首/剑/钝器/斧/拳套/法杖/弓弩/太刀）验证不限小类
				var wtype: int = [1, 2, 3, 4, 5, 6, 7, 11][i % 8]
				g = _find_weapon(s, wtype)
			else:
				var want_types := XTianqiRunewords.slot_types(r)
				if types != want_types or types.size() != 9:
					text_fails.append([rname, "bad_armor_types", types])
				var et_name := str(types[i % types.size()])
				var et_id := sys_etypes.find(et_name)
				g = _find_armor(s, et_id)
			# 从图鉴画出的材料顺序（info.orbs）反查物品并逐颗真镶
			var orbs_shown: Array = info.get("orbs", [])
			if orbs_shown.size() != (r.get("materials", []) as Array).size():
				craft_fails.append([rname, "orb_count_mismatch", orbs_shown.size(), r.materials.size()])
				continue
			for o in orbs_shown:
				var oname := str(o.get("name", ""))
				if not orb_name_map.has(oname):
					orb_name_map[oname] = _find_item_by_name(oname)
				var item_id := int(orb_name_map[oname])
				var item := XDB.rec("Items", item_id)
				if item.is_empty():
					craft_fails.append([rname, "missing_item", oname])
					break
				var why := XGearUpgrade.reason(g, item, 1)
				if why != "":
					craft_fails.append([rname, "upgrade_blocked", oname, why])
					break
				XGearUpgrade.apply_effects(g, item, false, s)
			var crafted := XTianqiRunewords.recipe_of_gear(g)
			if int(crafted.get("id", 0)) != rid or str(g.get("runewordName", "")) != rname:
				craft_fails.append([rname, "craft_mismatch", g.get("runewords", []), g.get("runewordName", "")])
			# 校验效果文字、招牌、档位、底注、无禁词
			var eff_text := _flat_effects(info)
			var sl := XTianqiRunewords.stat_line(r)
			if sl != "" and not eff_text.contains(sl):
				text_fails.append([rname, "missing_stat_line", sl, eff_text])
			if not eff_text.contains(str(r.get("signature_name", ""))) or not eff_text.contains(str(r.get("signature_desc", ""))):
				text_fails.append([rname, "missing_signature", eff_text])
			if bool(r.get("team_unique", false)) and not eff_text.contains("全队同名不叠"):
				text_fails.append([rname, "missing_team_unique", eff_text])
			if str(info.get("tier_line", "")) != XTianqiRunewords.tier_label(r):
				text_fails.append([rname, "bad_tier_line", info.get("tier_line", "")])
			if str(info.get("gem_note", "")) != XTianqiRunewords.BOOK_NOTE:
				text_fails.append([rname, "bad_note", info.get("gem_note", "")])
			var all_txt := eff_text + str(info.get("tier_line", "")) + str(info.get("gem_note", "")) + JSON.stringify(ops)
			for bw in bad_words:
				if all_txt.contains(bw):
					text_fails.append([rname, "bad_word", bw])
	check("all_36_crafted_from_book", craft_fails.is_empty(), craft_fails.slice(0, 5))
	check("all_36_text_and_fields_match", text_fails.is_empty(), text_fails.slice(0, 5))

	# 边界：非 armor_etypes 栏位（如护符 etypeId=12）按防具配方镶不成有效启封符文之语
	var talisman := _find_armor(s, 12)
	if not talisman.is_empty():
		for m in (armors[0].materials as Array):
			XGearUpgrade.apply_effects(talisman, XDB.rec("Items", int(m)), false, s)
		check("non_armor_slot_not_crafted", XTianqiRunewords.recipe_of_gear(talisman).is_empty(), talisman.get("runewords", []))

	# 层数未到时：图鉴仍显示全部 36 条（方便玩家提前查阅）并标出解锁层数
	var s1 := _tianqi_state(1)
	var lists_f1 := XInlayBook.recipes()
	check("floor1_still_lists_all_36", lists_f1[0].size() == 21 and lists_f1[1].size() == 15, [lists_f1[0].size(), lists_f1[1].size()])
	XState.current = s

	# 回退开关：XTianqiRunewords.ENABLED = false 回到原版 117 武器＋115 防具
	XTianqiRunewords.ENABLED = false
	var lists_off := XInlayBook.recipes()
	check("rollback_restores_orig_lists", lists_off[0].size() == 117 and lists_off[1].size() == 115, [lists_off[0].size(), lists_off[1].size()])
	XTianqiRunewords.ENABLED = true

	# 西游档零改动：仍读原版 117 武器＋115 防具与原版模板属性
	var s_xy := XState.new_game_blank()
	XState.current = s_xy
	var lists_xy := XInlayBook.recipes()
	var info_xy := XSkinBookPage.inlay_info(lists_xy[0][0], 0)
	check("xiyou_unchanged", lists_xy[0].size() == 117 and lists_xy[1].size() == 115 and bool(info_xy.get("has_tpl", false)) and not bool(info_xy.get("tianqi_rw", false)), [lists_xy[0].size(), lists_xy[1].size()])

	# 截图（两种屏幕各一张）：回到启封档打开新界面镶嵌图鉴，选中 6 颗三档配方展示完整排版（档位/部位/效果/全队唯一/6颗顺序/底注）
	XState.current = s
	var book := XInlayBook.new()
	add_child(book)
	await frames(3)
	check("skin_page_built", book.skin != null and book.list.size() == 21)
	# 16:9 截武器页签（选「祭礼」或「冻血」等 6 颗三档配方；先定位「战争呐喊」展示数段＋招牌＋全队同名不叠＋6 颗符石神文）
	var warcry_idx := -1
	for i in book.lists[0].size():
		if int(book.lists[0][i].get("id", 0)) == 140:
			warcry_idx = i
			break
	if warcry_idx >= 0:
		book._select(warcry_idx)
		await frames(2)
	await shot("inlay_book_16x9", Vector2i(800, 450))
	# 20:9 截防具页签（选「庇护者」展示 9 个防具部位＋数段＋招牌＋全队同名不叠＋6 颗顺序）
	book.switch_type(1, false)
	var sanc_idx := -1
	for i in book.lists[1].size():
		if int(book.lists[1][i].get("id", 0)) == 187:
			sanc_idx = i
			break
	if sanc_idx >= 0:
		book._select(sanc_idx)
		await frames(2)
	await shot("inlay_book_20x9", Vector2i(1000, 450))
	book.queue_free()
	await frames(2)

	var passed := results.filter(func(x): return x.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
