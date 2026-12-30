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

	# 层数未到时：图鉴仍显示全部 36 条（方便玩家提前查阅），未解锁行变灰、标「第 N 层解锁」、详情给未解锁警示（P2-2）
	var s1 := _tianqi_state(1)
	var lists_f1 := XInlayBook.recipes()
	check("floor1_still_lists_all_36", lists_f1[0].size() == 21 and lists_f1[1].size() == 15, [lists_f1[0].size(), lists_f1[1].size()])
	var rec_sun := XTianqiRunewords.recipe_by_id(44)     # 曜日：一档 6 层
	var rec_rope := XTianqiRunewords.recipe_by_id(162)   # 捆仙绳：二档 16 层
	var rec_oath := XTianqiRunewords.recipe_by_id(106)   # 丹书铁券：三档 26 层
	var row_oath_f1 := XSkinBookPage.inlay_row(rec_oath, 0)
	var info_oath_f1 := XSkinBookPage.inlay_info(rec_oath, 0)
	var ops_oath_f1 := XInlayBook.status_ops(rec_oath, 0)
	check("p2_2_floor1_locked_dim_and_label",
		bool(row_oath_f1.get("disabled", false))
		and row_oath_f1.get("color") == XUiSkin.TEXT_3
		and str(row_oath_f1.get("right", "")) == "第 26 层解锁"
		and row_oath_f1.get("right_color") == XUiSkin.DOWN
		and not bool(info_oath_f1.get("unlocked", true))
		and info_oath_f1.get("color") == XUiSkin.TEXT_3
		and str(info_oath_f1.get("tier_line", "")) == "第 26 层解锁 · 6 颗"
		and str(info_oath_f1.get("lock_notice", "")) == "未解锁：到达第 26 层后镶嵌才生效。"
		and JSON.stringify(ops_oath_f1).contains("未解锁：到达第 26 层后镶嵌才生效。"),
		[row_oath_f1, info_oath_f1.get("tier_line"), info_oath_f1.get("lock_notice")])

	# 10 层：一档解锁正常着品质色，二档仍灰并标「第 16 层解锁」
	s1.set_variable(20, 10)
	var row_sun_f10 := XSkinBookPage.inlay_row(rec_sun, 0)
	var info_sun_f10 := XSkinBookPage.inlay_info(rec_sun, 0)
	var row_rope_f10 := XSkinBookPage.inlay_row(rec_rope, 1)
	check("p2_2_floor10_tier1_open_tier2_locked",
		not bool(row_sun_f10.get("disabled", false))
		and str(row_sun_f10.get("right", "")) == "6 层"
		and bool(info_sun_f10.get("unlocked", false))
		and str(info_sun_f10.get("lock_notice", "")) == ""
		and bool(row_rope_f10.get("disabled", false))
		and str(row_rope_f10.get("right", "")) == "第 16 层解锁"
		and row_rope_f10.get("right_color") == XUiSkin.DOWN,
		[row_sun_f10, row_rope_f10])

	# P2-2：5 层在物品页走真镶嵌凑成未解锁的「曜日」(300×3) → 扣材料前弹现成 XSkinConfirm，取消不扣，确认才扣
	var s5 := _tianqi_state(5)
	var g_lock := _find_weapon(s5, 2)
	s5.gear.append(g_lock)
	s5.gain_item(300, 3)
	XGearUpgrade.apply(s5, g_lock, 300)
	XGearUpgrade.apply(s5, g_lock, 300)
	var pre_locked := XTianqiRunewords.locked_recipe_if_inlay(g_lock, 300, s5)
	var item_ui := XItemScene.new()
	add_child(item_ui)
	await frames(2)
	item_ui._item = g_lock
	item_ui._mode = "upgrade"
	var mats5 := item_ui.materials()
	var idx300 := -1
	for mi in mats5.size():
		if int(mats5[mi].rec.get("id", 0)) == 300:
			idx300 = mi
			break
	item_ui._up_index = idx300
	item_ui._ok()
	var dlg_opened := item_ui._upgrade_confirm != null and is_instance_valid(item_ui._upgrade_confirm)
	var dlg_danger := dlg_opened and item_ui._upgrade_confirm.danger and item_ui._upgrade_confirm.index == 1
	var dlg_text_ok := dlg_opened and item_ui._upgrade_confirm.title == "符文之语尚未解锁" and item_ui._upgrade_confirm.body.contains("曜日") and item_ui._upgrade_confirm.body.contains("第 6 层解锁") and item_ui._upgrade_confirm.body.contains("当前第 5 层")
	var before_cancel_kept := s5.item_count(300) == 1 and int(g_lock.upgradeSlots) == 4
	if dlg_opened:
		item_ui._upgrade_confirm.activate(1)  # 选「取消」
	await frames(1)
	var after_cancel_kept := item_ui._upgrade_confirm == null and s5.item_count(300) == 1 and int(g_lock.upgradeSlots) == 4 and (g_lock.get("runewords", []) as Array).is_empty()
	# 再次按确定并选「仍要镶嵌」
	item_ui._ok()
	if item_ui._upgrade_confirm != null:
		item_ui._upgrade_confirm.activate(0)
	await frames(1)
	var after_confirm_spent := item_ui._upgrade_confirm == null and s5.item_count(300) == 0 and int(g_lock.upgradeSlots) == 3 and (g_lock.get("runewords", []) as Array).is_empty()
	# 6 层同材料：已解锁，不弹确认框直接做成曜日
	s5.set_variable(20, 6)
	var g_open := _find_weapon(s5, 2)
	s5.gear.append(g_open)
	s5.gain_item(300, 3)
	XGearUpgrade.apply(s5, g_open, 300)
	XGearUpgrade.apply(s5, g_open, 300)
	item_ui._item = g_open
	item_ui._mode = "upgrade"
	var mats6 := item_ui.materials()
	idx300 = -1
	for mi in mats6.size():
		if int(mats6[mi].rec.get("id", 0)) == 300:
			idx300 = mi
			break
	item_ui._up_index = idx300
	item_ui._ok()
	var floor6_direct := item_ui._upgrade_confirm == null and s5.item_count(300) == 0 and int(XTianqiRunewords.recipe_of_gear(g_open).get("id", 0)) == 44
	item_ui.queue_free()
	await frames(2)
	check("p2_2_inlay_confirm_before_spend",
		int(pre_locked.get("id", 0)) == 44 and dlg_opened and dlg_danger and dlg_text_ok and before_cancel_kept and after_cancel_kept and after_confirm_spent and floor6_direct,
		[pre_locked.get("id", 0), dlg_opened, dlg_danger, dlg_text_ok, before_cancel_kept, after_cancel_kept, after_confirm_spent, floor6_direct])

	# P2-1：入殓师 (+10%) / 致残之毒 (+15%) 持续伤害每跳真吃加成、直击不乘（只乘一次）、与余烬枝／白印同池相加、首领 5% 封顶不破
	XState.current = s
	var dot_s := _tianqi_state(30)
	var da: XActor = dot_s.battle_members()[0]
	da.change_level(60)
	var w_slot := da.equip_slots().find(1)
	var g_bare := _find_weapon(dot_s, 2)
	var g_burial := g_bare.duplicate(true)
	g_burial["instanceId"] = str(g_bare.get("instanceId", "t1010")) + "_burial"
	for m in (XTianqiRunewords.recipe_by_id(13).materials as Array):
		XGearUpgrade.apply_effects(g_burial, XDB.rec("Items", int(m)), false, dot_s)
	var g_cripple := g_bare.duplicate(true)
	g_cripple["instanceId"] = str(g_bare.get("instanceId", "t1010")) + "_cripple"
	for m in (XTianqiRunewords.recipe_by_id(54).materials as Array):
		XGearUpgrade.apply_effects(g_cripple, XDB.rec("Items", int(m)), false, dot_s)
	var dot_e := XEnemy.new().setup(1, 60, 1000000.0)
	dot_e.add_param(0, 5000000)
	dot_e.recover_all()
	var dot_lg := XBattleLogic.new()
	dot_lg.setup(2, dot_s, XBattleRandom.create("0000000000001010"))
	dot_lg.enemies = [dot_e]
	da = dot_lg.actors[0]
	da.equips[w_slot] = g_cripple
	da.refresh_passive()
	# 1) 直击不吃 dot 数段：带「持续伤害」标签的 4845 三魔术*火直击 attack_mult == 1.0
	var sk4845 := XDB.rec("Skills", 4845)
	var direct_m := XTianqiRunewords.attack_mult(da, dot_e, sk4845)
	var pct_crip := XTianqiRunewords.dot_bonus_pct(da)
	var mult_crip := XTianqiRunewords.dot_mult(da)
	# 2) XExtDot 实跳写死数（公式型 487 骨毒，关闭波动由 a.mhp 算，对比 无语／入殓师 +10%／致残之毒 +15%）
	var st487: Dictionary = XDB.rec("States", 487).duplicate(true)
	(st487["dot"] as Dictionary)["variance"] = 0
	var _run_extdot := func(eq_w: Dictionary, standalone_on: bool) -> float:
		var prev_st := XTianqiRunewords.STANDALONE
		XTianqiRunewords.STANDALONE = standalone_on
		da.equips[w_slot] = eq_w
		da.refresh_passive()
		dot_e.hp = dot_e.mhp
		dot_e.state_ids = [487]
		dot_e.state_origins[487] = weakref(da)
		var rc := dot_lg._operation_resources(dot_e)
		var tlogs := []
		XExtDot._one(dot_lg, rc, dot_e, st487, tlogs)
		dot_lg._finish_lifecycle_operation(rc, dot_e)
		XTianqiRunewords.STANDALONE = prev_st
		return dot_e.mhp - dot_e.hp
	var ext_burial_0: float = _run_extdot.call(g_burial, false)
	var ext_burial: float = _run_extdot.call(g_burial, true)
	var ext_cripple_0: float = _run_extdot.call(g_cripple, false)
	var ext_cripple: float = _run_extdot.call(g_cripple, true)
	check("p2_1_dot_direct_1_extdot_exact",
		absf(direct_m - 1.0) < 1e-6 and absf(pct_crip - 15.0) < 1e-6 and absf(mult_crip - 1.15) < 1e-6
		and ext_burial_0 > 0.0 and ext_burial_0 < dot_e.mhp
		and absf(ext_burial - roundf(ext_burial_0 * 1.10)) <= 1.0
		and absf(ext_cripple - roundf(ext_cripple_0 * 1.15)) <= 1.0,
		[direct_m, pct_crip, ext_burial_0, ext_burial, ext_cripple_0, ext_cripple])

	# 3) 元素灼烧 dot_record 写死数：仅致残 +15% = 1150、仅入殓师 +10% = 1100、与余烬枝 (+15%) 同池相加 = 1300（非 1322）、5% 封顶不破
	da.equips[w_slot] = g_bare
	da.refresh_passive()
	var burn_0 := float(XTianqiElementEffects.dot_record(dot_e, 1000.0, da, 2).tick)
	da.equips[w_slot] = g_burial
	da.refresh_passive()
	var burn_10 := float(XTianqiElementEffects.dot_record(dot_e, 1000.0, da, 2).tick)
	da.equips[w_slot] = g_cripple
	da.refresh_passive()
	var burn_15 := float(XTianqiElementEffects.dot_record(dot_e, 1000.0, da, 2).tick)
	# 同池叠加余烬枝（+15%）＋致残之毒（+15%）→ +30% = 1300（非 1.15×1.15=1322）
	var g_yujin := XTianqiBreaker.make("yujinzhi", "seal", dot_s)
	g_yujin.upgradeSlots = 6
	g_yujin.originalUpgradeSlots = 6
	for m in (XTianqiRunewords.recipe_by_id(54).materials as Array):
		XGearUpgrade.apply_effects(g_yujin, XDB.rec("Items", int(m)), false, dot_s)
	da.keep_unequippable = true
	da.equips[w_slot] = g_yujin
	da.refresh_passive()
	var burn_30 := float(XTianqiElementEffects.dot_record(dot_e, 1000.0, da, 2).tick)
	var cap_limit := floorf(dot_e.mhp * 0.05)
	var burn_cap := float(XTianqiElementEffects.dot_record(dot_e, cap_limit, da, 2).tick)
	check("p2_1_elem_burn_exact_and_additive",
		absf(burn_0 - 1000.0) < 1e-6 and absf(burn_10 - 1100.0) < 1e-6 and absf(burn_15 - 1150.0) < 1e-6
		and absf(burn_30 - 1300.0) < 1e-6 and absf(burn_cap - cap_limit) < 1e-6,
		[burn_0, burn_10, burn_15, burn_30, burn_cap, cap_limit])

	# 4) 七印白印疫 plague_tick 同池相加（白印 +20% 与致残 +15% → ×1.35，非 1.20×1.15=1.38）
	var q_slots := da.equip_slots()
	var q_placed := 0
	for si in q_slots.size():
		if int(q_slots[si]) in [3, 4, 5] and q_placed < 2:
			var qe := _find_armor(dot_s, int(q_slots[si]))
			XTianqiQiyinEffects.mark(qe, {"kind": "set", "seal": "bai"})
			da.equips[si] = qe
			q_placed += 1
	var g_bai_bare := g_bare.duplicate(true)
	g_bai_bare["instanceId"] = str(g_bare.get("instanceId", "t1010")) + "_bai_bare"
	XTianqiQiyinEffects.mark(g_bai_bare, {"kind": "weapon", "seal": "bai", "wtype": "hidden"})
	var g_bai_crip := g_cripple.duplicate(true)
	g_bai_crip["instanceId"] = str(g_cripple.get("instanceId", "t1010")) + "_bai_crip"
	XTianqiQiyinEffects.mark(g_bai_crip, {"kind": "weapon", "seal": "bai", "wtype": "hidden"})
	da.equips[w_slot] = g_bai_bare
	da.refresh_passive()
	XTianqiQiyinEffects.start(dot_lg)
	var plg_bai := XTianqiQiyinEffects.plague_tick(dot_lg, da, dot_e, 1)
	da.equips[w_slot] = g_bai_crip
	da.refresh_passive()
	XTianqiQiyinEffects.start(dot_lg)
	var plg_bai_crip := XTianqiQiyinEffects.plague_tick(dot_lg, da, dot_e, 1)
	var plg_ratio := plg_bai_crip / maxf(1.0, plg_bai)
	check("p2_1_plague_additive_with_white_seal",
		plg_bai > 0.0 and absf(plg_ratio - (1.35 / 1.20)) < 0.005,
		[plg_bai, plg_bai_crip, plg_ratio, 1.35 / 1.20])

	# 5) 负 HP 再生持续伤害（状态 4 中毒 -10%）：普通敌吃 +15% 变为 -11.5%；首领仍被 D273 夹在 -5%
	dot_e.state_ids = [4]
	dot_e.state_origins[4] = weakref(da)
	da.equips[w_slot] = g_bare
	da.refresh_passive()
	var rr_bare := dot_e.regen_rates()
	da.equips[w_slot] = g_cripple
	da.refresh_passive()
	var rr_crip := dot_e.regen_rates()
	var boss_eid := 1
	for erec in XDB.table("Enemies"):
		if erec is Dictionary and int(erec.get("id", 0)) > 0:
			var pe := XEnemy.new().setup(int(erec.id), 60, 1000000.0)
			if XTianqiElements.is_boss_enemy(pe):
				boss_eid = int(erec.id)
				break
	var dot_boss := XEnemy.new().setup(boss_eid, 60, 1000000.0)
	dot_boss.add_param(0, 5000000)
	dot_boss.recover_all()
	dot_boss.state_ids = [4]
	dot_boss.state_origins[4] = weakref(da)
	var rr_boss := dot_boss.regen_rates()
	dot_lg.end_battle(0)
	check("p2_1_neg_hrg_exact_and_boss_cap",
		absf(float(rr_bare[0]) - (-0.10)) < 1e-6 and absf(float(rr_crip[0]) - (-0.115)) < 1e-6 and float(rr_boss[0]) >= -0.050001,
		[rr_bare[0], rr_crip[0], rr_boss[0]])

	# P2-3：捆仙绳对首领减速 -20%（不加强）切实影响下一回合出手顺序，且严格持续 1 回合（再下一回合恢复）
	var rp_s := _tianqi_state(30)
	var rp_a0: XActor = rp_s.battle_members()[0]
	var rp_a1: XActor = rp_s.battle_members()[1]
	rp_a0.change_level(60)
	rp_a1.change_level(60)
	var rp_aslot := rp_a0.equip_slots().find(4)
	var g_rope := _find_armor(rp_s, 4)
	for m in (XTianqiRunewords.recipe_by_id(162).materials as Array):
		XGearUpgrade.apply_effects(g_rope, XDB.rec("Items", int(m)), false, rp_s)
	rp_a0.equips[rp_aslot] = g_rope
	rp_a0.refresh_passive()
	var rp_boss := XEnemy.new().setup(boss_eid, 60, 1000000.0)
	rp_boss.add_param(0, 5000000)
	rp_boss.recover_all()
	var rp_lg := XBattleLogic.new()
	rp_lg.setup(2, rp_s, XBattleRandom.create("0000000000002023"))
	rp_lg.enemies = [rp_boss]
	rp_lg.actors = [rp_lg.actors[0], rp_lg.actors[1]]
	rp_a0 = rp_lg.actors[0]
	rp_a1 = rp_lg.actors[1]
	# 写死速度：Boss 4100、A0 5200（先手放捆仙绳）、A1 3700（稳在 3280 与 4100 之间）
	rp_a0.add_param(6, 5200 - int(rp_a0.agi))
	rp_a1.add_param(6, 3700 - int(rp_a1.agi))
	rp_boss.add_param(6, 4100 - int(rp_boss.agi))
	rp_a0.param_refresh()
	rp_a1.param_refresh()
	rp_boss.param_refresh()
	var boss_agi_before := float(rp_boss.agi)
	rp_lg.start_turn()
	# 确保初始 next_order 确实是 Boss 在 A1 之前（排除极小随机波动干扰：锁定 _speed 为精确速度比）
	rp_lg._speed[rp_a0] = 5200.0
	rp_lg._speed[rp_boss] = boss_agi_before
	rp_lg._speed[rp_a1] = boss_agi_before * 0.90
	rp_lg.next_order = [rp_a0, rp_boss, rp_a1]
	var before_idx_boss := rp_lg.next_order.find(rp_boss)
	var before_idx_a1 := rp_lg.next_order.find(rp_a1)
	rp_lg.execute(rp_a0, XTianqiRunewordSigs.rope_skill(), rp_boss)
	var boss_agi_slowed := float(rp_boss.agi)
	var after_next_boss := rp_lg.next_order.find(rp_boss)
	var after_next_a1 := rp_lg.next_order.find(rp_a1)
	# 回合 1 结束 → 回合 2 开始：回合 2 current_order 中 A1 抢在 Boss 之前，Boss 面板已恢复原速
	rp_lg.end_turn()
	var boss_agi_restored := float(rp_boss.agi)
	rp_lg.start_turn()
	var t2_idx_a1 := rp_lg.current_order.find(rp_a1)
	var t2_idx_boss := rp_lg.current_order.find(rp_boss)
	var slow_cleared: bool = not (XTianqiRunewordSigs._store(rp_lg).get("rope_boss_slow", {}) as Dictionary).has(rp_boss)
	rp_lg.end_turn()
	rp_lg.start_turn()
	var t3_agi := float(rp_boss.agi)
	rp_lg.end_battle(0)
	check("p2_3_rope_boss_slow_next_turn_order",
		boss_agi_before > 100.0
		and absf(boss_agi_slowed / boss_agi_before - 0.80) < 0.01
		and before_idx_boss < before_idx_a1
		and after_next_a1 < after_next_boss
		and t2_idx_a1 < t2_idx_boss
		and absf(boss_agi_restored - boss_agi_before) <= 1.0
		and slow_cleared
		and absf(t3_agi - boss_agi_before) <= 1.0,
		[boss_agi_before, boss_agi_slowed, boss_agi_restored, [before_idx_boss, before_idx_a1], [after_next_a1, after_next_boss], [t2_idx_a1, t2_idx_boss], slow_cleared, t3_agi])

	# P3-1～P3-5 文案写死核对
	XState.current = s
	var r162 := XTianqiRunewords.recipe_by_id(162)
	var r83 := XTianqiRunewords.recipe_by_id(83)
	var r65 := XTianqiRunewords.recipe_by_id(65)
	var r119 := XTianqiRunewords.recipe_by_id(119)
	var r125 := XTianqiRunewords.recipe_by_id(125)
	var rope_desc := str(XTianqiRunewordSigs.rope_skill().get("description", ""))
	check("p3_1_to_5_exact_texts",
		str(r162.get("signature_name", "")) == "捆仙"
		and str(r162.get("signature_desc", "")).contains("首领改为行动速度 −20%，1 回合")
		and rope_desc.contains("行动速度 −20%，1 回合") and not rope_desc.contains("敏捷")
		and str(r83.get("signature_desc", "")).contains("每次行动判定 1 次")
		and str(r65.get("signature_desc", "")).contains("每次行动至多 1 层")
		and str(r119.get("signature_desc", "")).contains("每次行动至多 1 层")
		and XTianqiRunewords.stat_line(XTianqiRunewords.recipe_by_id(21)) == "防御或掩护时承伤 −6%"
		and XTianqiRunewords.stat_line(XTianqiRunewords.recipe_by_id(32)) == "防御或掩护时承伤 −10%"
		and XTianqiRunewords.stat_line(XTianqiRunewords.recipe_by_id(187)) == "防御或掩护时承伤 −15%"
		and str(r125.get("signature_desc", "")).contains("目标双攻 −5%、自身双攻 +5%")
		and not str(r125.get("signature_desc", "")).contains("吸取目标 5% 双攻")
		and XTianqiRunewords.BOOK_NOTE.contains("取最靠前栏位")
		and not XTianqiRunewords.BOOK_NOTE.contains("默认"),
		[r162.get("signature_name"), r162.get("signature_desc"), rope_desc, XTianqiRunewords.stat_line(XTianqiRunewords.recipe_by_id(187)), XTianqiRunewords.BOOK_NOTE])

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
