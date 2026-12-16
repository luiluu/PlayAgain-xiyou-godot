extends Node
## 【小A·T825·未经审查】天启角色品质方案 A（D454／D455）专项：
## 1. 天启档方案 A 全员映射：弱者→史诗(3 紫)、强者→不朽(5 金)、超强者→神话(6 红)；成长型 95 三笠／173 饿狼按名单档定神话不随形态跳；180 五条悟未解锁／已解锁均神话；
## 2. 隐藏规则：天启图鉴与衣橱隐藏 14 名不开放／停用角色，占位 181～187 保持剪影规则，181/182 解锁后衣橱走 XDB.rec 归神话；
## 3. 天启衣橱 4 球（史诗／不朽／神话／典藏）与跨模式 totals() 缓存隔离；
## 4. 开局随机阵容、本机自选、旧回退页的卡片边框与档位标签色对齐品质色，标签文字保持「超强者／强者／弱者」；
## 5. 老存档零迁移（不写品质字段、不丢人、不降养成、不误踢出战栏）；
## 6. 西游档零改动（全员 167 人品质、图鉴目录与绘制、衣橱 8 档与列表前后 100% 一致）＋ ENABLED=false 一键回退；
## 带 -- --out=<目录> 且有窗口时截 16:9（800×450）和 20:9（1000×450）：图鉴／衣橱／开局页各一套（天启与西游对比）。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
const EntryScene = preload("res://modes/xiyou/entry.gd")

const HIDDEN_14 := [110, 111, 112, 113, 114, 121, 141, 143, 144, 145, 157, 160, 161, 166]
const PLACEHOLDERS := [181, 182, 183, 184, 185, 186, 187]
const NON_SUPER_MYTH_40 := [
	93, 94, 96, 100, 101, 102, 103, 104, 105, 106, 109, 115, 117, 118, 119, 120,
	123, 124, 127, 128, 129, 130, 131, 142, 146, 147, 148, 149, 150, 151, 153, 154,
	155, 156, 158, 159, 162, 164, 165, 174,
]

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
	for i in range(n):
		await get_tree().process_frame


func windowed() -> bool:
	return out_dir != "" and DisplayServer.get_name() != "headless"


func shot(name: String, sz := Vector2i(800, 450), expect_sz := Vector2i(-1, -1)) -> void:
	if not windowed():
		return
	var win := get_window()
	var old := win.size
	win.size = sz
	await frames(10)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := get_viewport().get_texture().get_image()
	var want := sz if expect_sz.x <= 0 else expect_sz
	check("shot_size_" + name, img.get_size() == want, [img.get_size(), want])
	check("shot_save_" + name, img.save_png(out_dir.path_join(name + ".png")) == OK)
	win.size = old
	await frames(3)


func shots(name: String) -> void:
	if not windowed():
		return
	await shot(name + "_16x9", Vector2i(800, 450))
	await shot(name + "_20x9", Vector2i(1000, 450))


func _make_state(tq: bool, diff := "lianyu") -> XState:
	var s := XState.new_game_blank()
	s.party.clear()
	if tq:
		s.flags["tianqi"] = {"rules": 1, "difficulty": diff, "lineup": [107, 95, 93, 11, 94]}
		XTianqi._joining = true
		for id in [107, 95, 93, 11, 94]:
			s.add_actor(id)
		XTianqi._joining = false
	else:
		for id in [11, 93, 94, 95]:
			s.add_actor(id)
	XState.current = s
	XTextFix.sync_mode()
	return s


func _color_rgb_eq(a: Color, b: Color) -> bool:
	return is_equal_approx(a.r, b.r) and is_equal_approx(a.g, b.g) and is_equal_approx(a.b, b.b)


func _run() -> void:
	TestEnv.isolate("xiyou_tianqi_actor_quality")
	var was_enabled := XTianqiActorQuality.ENABLED
	var was_gojo_ovr := XGojo.unlock_override
	var was_ph_ovr := XTianqiPlaceholders.unlock_override.duplicate()
	var was_fp_ovr := XTianqi.local_free_pick_override
	var was_motion := XUiSkin.motion_override
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XTianqiActorQuality.ENABLED = true
	XTianqiPlaceholders.unlock_override = {}
	XGojo.unlock_override = -1

	_test_tianqi_mapping_and_growth()
	_test_hiding_and_placeholders()
	_test_wardrobe_4_tabs_and_cache()
	await _test_start_free_pick_and_legacy_colors()
	_test_legacy_save_roundtrip()
	_test_xiyou_untouched_and_rollback()
	if windowed():
		await _capture_screenshots()

	XTianqiActorQuality.ENABLED = was_enabled
	XGojo.unlock_override = was_gojo_ovr
	XTianqiPlaceholders.unlock_override = was_ph_ovr
	XTianqi.local_free_pick_override = was_fp_ovr
	XUiSkin.motion_override = was_motion
	XState.current = null
	XTextFix.sync_mode()
	for pl in XSound._players:
		if is_instance_valid(pl):
			pl.stop()
			pl.stream = null
	await frames(2)
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _test_tianqi_mapping_and_growth() -> void:
	var s := _make_state(true, "lianyu")
	XGojo.unlock_override = 1
	var bad := []
	var counts := {3: 0, 5: 0, 6: 0}
	var actors: Array = XDB.table("Actors")
	for i in range(1, actors.size()):
		var a = actors[i]
		if not (a is Dictionary) or str(a.get("name", "")) == "":
			continue
		if XTianqiPlaceholders.is_placeholder(i) or HIDDEN_14.has(i):
			continue
		var tier := XTianqiSkills.tier_of(i, true)
		var want := 6 if tier == XTier.SUPER else (5 if tier == XTier.STRONG else 3)
		var g := XQuality.actor_grade(i, s)
		if g != want:
			bad.append([i, tier, g, want])
		else:
			counts[g] = int(counts.get(g, 0)) + 1
	check("tq.all_154_exact", bad.is_empty() and counts[3] == 83 and counts[5] == 54 and counts[6] == 17, {"bad": bad.slice(0, 5), "counts": counts})

	# 40 名非超强者原神话全降档（36 强→不朽 5、4 弱→史诗 3）
	var bad40 := []
	for id in NON_SUPER_MYTH_40:
		var tier := XTianqiSkills.tier_of(id, true)
		var want := 5 if tier == XTier.STRONG else 3
		if XQuality.actor_grade(id, s) != want or XQuality.actor_grade(id, s) == 6:
			bad40.append([id, tier, XQuality.actor_grade(id, s)])
	check("tq.non_super_40_demoted", bad40.is_empty(), bad40)
	check("tq.weak_myth_4_epic", [94, 103, 105, 156].all(func(id): return XQuality.actor_grade(id, s) == 3 and XQuality.actor_grade_name(id, s) == "史诗"))
	check("tq.low_strong_6_immortal", [1, 2, 13, 22, 70, 99].all(func(id): return XQuality.actor_grade(id, s) == 5 and XQuality.actor_grade_name(id, s) == "不朽"))

	# 成长型超强者 95 三笠 / 173 饿狼：战斗档位从弱→强→超变化时，品质恒为神话(6)
	s.set_variable(1490, 0)
	s.actor_advance[95] = 0
	s.actor_advance[173] = 0
	var g95_0 := XQuality.actor_grade(95, s)
	var g173_0 := XQuality.actor_grade(173, s)
	check("tq.growth_initial_battle_weak", XTianqiSkills.battle_tier(95, s) == XTier.WEAK and XTianqiSkills.battle_tier(173, s) == XTier.WEAK)
	s.set_variable(1490, 10)
	s.actor_advance[95] = 2
	s.actor_advance[173] = 2
	var g95_1 := XQuality.actor_grade(95, s)
	var g173_1 := XQuality.actor_grade(173, s)
	s.actor_advance[95] = 4
	s.actor_advance[173] = 4
	var g95_2 := XQuality.actor_grade(95, s)
	var g173_2 := XQuality.actor_grade(173, s)
	check("tq.growth_always_mythic", [g95_0, g95_1, g95_2, g173_0, g173_1, g173_2].all(func(g): return g == 6), [g95_0, g95_1, g95_2, g173_0, g173_1, g173_2])

	# 180 五条悟：无论最强之名锁没锁，在天启图鉴与衣橱均可见且定神话
	XGojo.unlock_override = 0
	check("tq.gojo_locked_still_mythic", XQuality.actor_grade(180, s) == 6 and not XTianqiActorQuality.hide_in_book(180, s) and XActorBook.index_ids().has(180))
	XGojo.unlock_override = 1
	check("tq.gojo_unlocked_mythic", XQuality.actor_grade(180, s) == 6 and XActorBook.index_ids().has(180))

	# 新旧图鉴一致性
	var i95 := XSkinBookPage.actor_info(95)
	var i93 := XSkinBookPage.actor_info(93)
	var i94 := XSkinBookPage.actor_info(94)
	check("tq.skin_book_quality", i95.quality == "神话" and i95.name_color == XUiSkin.quality_color(6)
		and i93.quality == "不朽" and i93.name_color == XUiSkin.quality_color(5)
		and i94.quality == "史诗" and i94.name_color == XUiSkin.quality_color(3), [i95.quality, i93.quality, i94.quality])
	var ops95 := XActorBook.status_ops(95, func(t, sz): return XActorBook.js_width(t, sz))
	var ops93 := XActorBook.status_ops(93, func(t, sz): return XActorBook.js_width(t, sz))
	check("tq.old_book_quality", ops95.any(func(o): return o[0] == "t" and str(o[1]) == "神话")
		and ops93.any(func(o): return o[0] == "t" and str(o[1]) == "不朽"))


func _test_hiding_and_placeholders() -> void:
	var s := _make_state(true, "lianyu")
	XGojo.unlock_override = 0
	XTianqiPlaceholders.unlock_override = {}
	var book_ids := XActorBook.index_ids()
	var leaked_book := HIDDEN_14.filter(func(id): return book_ids.has(id))
	check("tq.book_hides_14", leaked_book.is_empty(), leaked_book)
	check("tq.book_keeps_placeholders", PLACEHOLDERS.all(func(id): return book_ids.has(id) and XTianqiPlaceholders.book_silhouette(id)))
	check("tq.book_keeps_146_canglong", book_ids.has(146) and XQuality.actor_grade(146, s) == 5)

	# 未解锁占位角色不进衣橱
	var leaked_w := []
	for k in XChangeClothes.categories().size():
		for e in XChangeClothes.list(k):
			var eid := int(e.get("id", 0))
			if HIDDEN_14.has(eid) or PLACEHOLDERS.has(eid):
				leaked_w.append([k, eid])
	check("tq.wardrobe_hides_14_and_locked_ph", leaked_w.is_empty(), leaked_w)

	# 解锁 181 芙空 / 182 咩咩子 / 183 轮回者·里德：全貌图鉴＋衣橱均入神话，且 181/182 走 XDB.rec
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	var myth_list := XChangeClothes.list(2)
	var r181 = myth_list.filter(func(e): return int(e.get("id", 0)) == 181)
	var r182 = myth_list.filter(func(e): return int(e.get("id", 0)) == 182)
	var r183 = myth_list.filter(func(e): return int(e.get("id", 0)) == 183)
	check("tq.ph_unlocked_wardrobe_mythic", r181.size() == 1 and r182.size() == 1 and r183.size() == 1
		and bool(r181[0].get("_tq_fukong_k1", false)) and bool(r182[0].get("_tq_fukong_k1", false)),
		[r181.size(), r182.size(), r183.size()])
	check("tq.ph_unlocked_book_mythic", XSkinBookPage.actor_info(181).quality == "神话"
		and XSkinBookPage.actor_info(182).quality == "神话"
		and XSkinBookPage.actor_info(183).quality == "神话")
	# 即使关掉天启品质开关，天启衣橱仍走 XDB.rec（181/182 原生 Actorquality=10 进第 6 档神话，不掉普通）
	XTianqiActorQuality.ENABLED = false
	var legacy_myth_ids := XChangeClothes.list(6).map(func(e): return int(e.id))
	var legacy_norm_ids := XChangeClothes.list(0).map(func(e): return int(e.id))
	check("tq.fukong_rec_even_rollback", legacy_myth_ids.has(181) and legacy_myth_ids.has(182)
		and not legacy_norm_ids.has(181) and not legacy_norm_ids.has(182))
	XTianqiActorQuality.ENABLED = true
	XTianqiPlaceholders.unlock_override = {}


func _test_wardrobe_4_tabs_and_cache() -> void:
	var stq := _make_state(true, "lianyu")
	XConfig.clothes_unlocked().clear()
	XChangeClothes.unlock(11)
	XChangeClothes.unlock(93)
	XChangeClothes.unlock(95)
	check("tq.wardrobe_4_categories", XChangeClothes.categories() == ["史诗", "不朽", "神话", "典藏"], XChangeClothes.categories())
	var n0 := XChangeClothes.list(0).size()
	var n1 := XChangeClothes.list(1).size()
	var n2 := XChangeClothes.list(2).size()
	var n3 := XChangeClothes.list(3).size()
	check("tq.wardrobe_4_counts", n0 == 83 and n1 == 54 and n2 == 17 and n3 == XChangeClothes.entries().size(), [n0, n1, n2, n3])
	var t_tq := XSkinChangeClothesPage.totals()
	check("tq.wardrobe_totals", t_tq == [3, 154 + n3], t_tq)
	# 切到西游档再切回天启档：totals 缓存不串档
	var sxy := _make_state(false)
	var t_xy := XSkinChangeClothesPage.totals()
	check("xy.wardrobe_totals_isolated", t_xy[1] == 167 + n3 and t_xy[1] != t_tq[1], [t_xy, t_tq])
	XState.current = stq
	var t_tq2 := XSkinChangeClothesPage.totals()
	check("tq.wardrobe_totals_restored", t_tq2 == t_tq, [t_tq2, t_tq])


func _find_label(root: Node, text: String) -> Label:
	if root is Label and (root as Label).text == text:
		return root
	for c in root.get_children():
		var hit := _find_label(c, text)
		if hit != null:
			return hit
	return null


func _test_start_free_pick_and_legacy_colors() -> void:
	XState.current = null
	XTextFix.sync_mode()
	var lineup := [107, 95, 93, 11, 94]  # 超强、成长超强、强、弱、原神话弱
	var sp := XTianqiStartPage.new()
	add_child(sp)
	sp.build_lineup(3, "lianyu", lineup, func(): pass)
	await frames(2)
	var wants := [
		[0, XTier.SUPER, XUiSkin.quality_color(6)],
		[1, XTier.SUPER, XUiSkin.quality_color(6)],
		[2, XTier.STRONG, XUiSkin.quality_color(5)],
		[3, XTier.WEAK, XUiSkin.quality_color(3)],
		[4, XTier.WEAK, XUiSkin.quality_color(3)],
	]
	for w in wants:
		var card := sp.stage.get_node("TianqiActor%d" % int(w[0])) as Panel
		var sb := card.get_theme_stylebox("panel") as StyleBoxFlat
		var lbl := _find_label(card, str(w[1]))
		var want_c: Color = w[2]
		check("start.card_color_%d" % int(w[0]), sb != null and _color_rgb_eq(sb.border_color, want_c)
			and lbl != null and _color_rgb_eq(lbl.get_theme_color("font_color"), want_c),
			[sb.border_color if sb else null, lbl.get_theme_color("font_color") if lbl else null, want_c])
	sp.queue_free()

	# 本机自选颜色
	check("freepick.tier_colors",
		_color_rgb_eq(XTianqiFreePick._tier_color(XTier.SUPER), XUiSkin.quality_color(6))
		and _color_rgb_eq(XTianqiFreePick._tier_color(XTier.STRONG), XUiSkin.quality_color(5))
		and _color_rgb_eq(XTianqiFreePick._tier_color(XTier.WEAK), XUiSkin.quality_color(3)))

	# 旧回退页 entry.gd._tq_actor_row 边框＋标签色
	var ent := EntryScene.new()
	for spec in [[107, XTier.SUPER, 6], [93, XTier.STRONG, 5], [11, XTier.WEAK, 3]]:
		var row := ent._tq_actor_row(int(spec[0]), int(spec[0]) == 107)
		var want_leg := XQuality.parse_rgba(str(XQuality.config().colors[int(spec[2])]))
		var sb := row.get_theme_stylebox("panel") as StyleBoxFlat
		var lbl := _find_label(row, str(spec[1]))
		check("entry.legacy_row_%d" % int(spec[0]), row is PanelContainer and sb != null
			and _color_rgb_eq(sb.border_color, want_leg)
			and lbl != null and _color_rgb_eq(lbl.get_theme_color("font_color"), want_leg))
		row.free()
	ent.free()

	# 回退开关关掉时恢复旧色（超强金、强蓝、弱灰）
	XTianqiActorQuality.ENABLED = false
	check("freepick.rollback_colors",
		_color_rgb_eq(XTianqiFreePick._tier_color(XTier.SUPER), XUiSkin.GOLD)
		and _color_rgb_eq(XTianqiFreePick._tier_color(XTier.STRONG), XUiSkin.MP)
		and _color_rgb_eq(XTianqiFreePick._tier_color(XTier.WEAK), XUiSkin.TEXT_2))
	XTianqiActorQuality.ENABLED = true
	await frames(1)


func _test_legacy_save_roundtrip() -> void:
	var s := _make_state(true, "lianyu")
	s.actor_max_level = 99
	s.battle_slots = [107, 95, 93, 11, 94]
	s.saved_actors.assign([173])
	s.actor(93).change_level(45)
	s.actor(93).exp_total = 123456
	s.actor(95).change_level(50)
	s.actor_advance[95] = 2
	s.actor_advance[93] = 1
	var raw_dict := s.to_dict()
	var serialized := JSON.stringify(raw_dict)
	check("save.no_quality_field", not serialized.contains("Actorquality") and not serialized.contains("actorQuality"))
	var loaded := XState.from_dict(JSON.parse_string(serialized))
	XState.current = loaded
	var kicked := XItemMarks.enforce_party(loaded)
	check("save.roundtrip_intact", not kicked and loaded.party == s.party and loaded.battle_slots == [107, 95, 93, 11, 94]
		and loaded.saved_actors == [173] and loaded.actor(93).level == 45 and loaded.actor(93).exp_total == 123456
		and XAdvance.rank(loaded, 95) == 2 and XAdvance.rank(loaded, 93) == 1,
		[kicked, loaded.party, loaded.battle_slots, loaded.saved_actors, loaded.actor(93).level, loaded.actor(93).exp_total, XAdvance.rank(loaded, 95)])


func _test_xiyou_untouched_and_rollback() -> void:
	var sxy := _make_state(false)
	var actors: Array = XDB.table("Actors")
	# 1) 全员 167 名数据库角色在西游档下的品质与原生 Actorquality 100% 一致
	var diff_xy := []
	for i in range(1, actors.size()):
		var a = actors[i]
		if not (a is Dictionary) or str(a.get("name", "")) == "" or i >= 180:
			continue
		var want := XQuality.actor_legacy_grade(a)
		var got := XQuality.actor_grade(i, sxy)
		if got != want:
			diff_xy.append([i, got, want])
	check("xiyou.all_167_unchanged", diff_xy.is_empty(), diff_xy.slice(0, 5))
	check("xiyou.spot_checks", XQuality.actor_grade(93, sxy) == 6 and XQuality.actor_grade(95, sxy) == 5
		and XQuality.actor_grade(94, sxy) == 6 and XQuality.actor_grade(99, sxy) == 0
		and XQuality.actor_grade(22, sxy) == 1 and XQuality.actor_grade(13, sxy) == 2 and XQuality.actor_grade(1, sxy) == 3)

	# 2) 西游档下 ENABLED=true 与 ENABLED=false 图鉴目录、status_ops、衣橱 8 档与列表完全一致
	var xy_book_on := XActorBook.index_ids()
	var xy_cats_on := XChangeClothes.categories()
	var xy_lists_on := []
	for k in 8:
		xy_lists_on.append(XChangeClothes.list(k).map(func(e): return int(e.id)))
	var xy_ops_on := {}
	for pid in [1, 11, 93, 94, 95, 107, 110]:
		xy_ops_on[pid] = JSON.stringify(XActorBook.status_ops(pid, func(t, sz): return XActorBook.js_width(t, sz)))
	XTianqiActorQuality.ENABLED = false
	var xy_book_off := XActorBook.index_ids()
	var xy_cats_off := XChangeClothes.categories()
	var xy_lists_off := []
	for k in 8:
		xy_lists_off.append(XChangeClothes.list(k).map(func(e): return int(e.id)))
	var xy_ops_same := true
	for pid in [1, 11, 93, 94, 95, 107, 110]:
		if JSON.stringify(XActorBook.status_ops(pid, func(t, sz): return XActorBook.js_width(t, sz))) != xy_ops_on[pid]:
			xy_ops_same = false
	check("xiyou.book_identical", xy_book_on == xy_book_off and xy_ops_same and xy_book_on.has(110))
	check("xiyou.wardrobe_8_identical", xy_cats_on == Array(XChangeClothes.CATEGORIES) and xy_cats_on == xy_cats_off
		and xy_lists_on == xy_lists_off and xy_lists_on[6].size() == 65, [xy_cats_on.size(), xy_lists_on[6].size()])

	# 3) 天启档开关回退：ENABLED=false 回到原版 8 档＋原品质＋原图鉴目录
	var stq := _make_state(true, "lianyu")
	check("tq.rollback_restores", XQuality.actor_grade(93, stq) == 6 and XQuality.actor_grade(95, stq) == 5
		and XChangeClothes.categories().size() == 8 and XActorBook.index_ids().has(110))
	XTianqiActorQuality.ENABLED = true


func _capture_screenshots() -> void:
	# 1. 天启图鉴（展示 95 三笠 已升神话红 & 93 头柱 已调不朽金）
	var stq := _make_state(true, "lianyu")
	XGojo.unlock_override = 1
	var book_tq := XActorBook.new()
	add_child(book_tq)
	await frames(3)
	book_tq.select(XActorBook.index_ids().find(95))
	await frames(2)
	await shots("t825_book_tianqi_95")
	book_tq.select(XActorBook.index_ids().find(93))
	await frames(2)
	await shots("t825_book_tianqi_93")
	book_tq.queue_free()
	await frames(2)

	# 2. 西游图鉴（93 炭治郎仍为神话红，零改动）
	var sxy := _make_state(false)
	var book_xy := XActorBook.new()
	add_child(book_xy)
	await frames(3)
	book_xy.select(XActorBook.index_ids().find(93))
	await frames(2)
	await shot("t825_book_xiyou_93_16x9", Vector2i(800, 450))
	book_xy.queue_free()
	await frames(2)

	# 3. 天启衣橱（4 球：史诗／不朽／神话／典藏，切到神话档展示 17 超强者含三笠）
	XState.current = stq
	XTextFix.sync_mode()
	XConfig.clothes_unlocked().clear()
	for uid in [11, 93, 95, 107, 167, 168, 172, 173, 180]:
		XChangeClothes.unlock(uid)
	var cl_tq := XChangeClothesScene.new()
	add_child(cl_tq)
	await frames(3)
	cl_tq._select_category(2)  # 神话档
	await frames(2)
	await shots("t825_wardrobe_tianqi")
	cl_tq.queue_free()
	await frames(2)

	# 4. 西游衣橱（原 8 档普通～典藏，进入分类页展示 8 档）
	XState.current = sxy
	XTextFix.sync_mode()
	var cl_xy := XChangeClothesScene.new()
	add_child(cl_xy)
	await frames(3)
	cl_xy.ok()  # 进入 8 档分类
	cl_xy._select_category(6)  # 神话档（65 人）
	await frames(2)
	await shot("t825_wardrobe_xiyou_16x9", Vector2i(800, 450))
	cl_xy.queue_free()
	await frames(2)

	# 5. 天启开局随机阵容页（含超强者红框红标、成长超强者红框红标、强者金框金标、弱者紫框紫标）
	XState.current = null
	XTextFix.sync_mode()
	var sp := XTianqiStartPage.new()
	add_child(sp)
	sp.build_lineup(3, "lianyu", [107, 95, 93, 11, 94], func(): pass)
	await frames(3)
	await shots("t825_start_tianqi")
	sp.queue_free()
	await frames(2)

	# 6. 西游标题／入口页对照（entry.tscn，西游模式零改动）
	var was_tq_en := XTianqi.ENABLED
	var was_title_en := XTianqiTitle.ENABLED
	XTianqi.ENABLED = false
	XTianqiTitle.ENABLED = false
	var ent := (load("res://modes/xiyou/entry.tscn") as PackedScene).instantiate()
	add_child(ent)
	await frames(4)
	await shot("t825_start_xiyou_16x9", Vector2i(800, 450))
	ent.queue_free()
	XTianqi.ENABLED = was_tq_en
	XTianqiTitle.ENABLED = was_title_en
	await frames(2)
