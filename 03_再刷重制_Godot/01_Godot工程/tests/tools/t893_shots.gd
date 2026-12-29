extends Node
## 工具（不是专项）：T893 技能类别界面截图（1280×720 与 手机横屏 2340×1080 触屏）。
## 用法（真窗口）：
##   07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t893_shots.tscn -- --out=<目录>
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const T := preload("res://tests/xiyou_tianqi_skill_text.gd")
var out_dir := ""
var sample_only := false
var step4_shots := false
var polish_shots := false
var cast4_shots := false  # T935：芙空、咩咩子、里德、奈叶卡面和两张被动
var rework_shots := false  # 返修（cc）：普攻、凡技、玄技、天技、治疗、复活、辅助各抽两招


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg == "--sample":
			sample_only = true
		elif arg == "--step4":
			step4_shots = true
		elif arg == "--cast4":
			cast4_shots = true
		elif arg == "--polish":
			polish_shots = true
		elif arg == "--rework":
			polish_shots = true
			rework_shots = true
	_run.call_deferred()


func _frames(n := 8) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := get_viewport().get_texture().get_image()
	if img.get_width() > 1600:
		var h := roundi(float(img.get_height()) * 1600.0 / float(img.get_width()))
		img.resize(1600, h, Image.INTERPOLATE_LANCZOS)
	img.save_jpg(out_dir.path_join(name + ".jpg"), 0.88)
	print("SHOT ", name)


func _win(w: int, h: int) -> void:
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT if w * 9 != h * 16 else Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = Vector2i(w, h)
	DisplayServer.window_set_size(Vector2i(w, h))
	await get_tree().create_timer(0.5).timeout
	await _frames(10)


func _skill(tag: String, s: XState, actor_id: int, skill_id: int, filter_cat := "", open_tip := false, open_state_name := "", filter_role := "") -> void:
	var page := XSkillScene.new()
	page.actor_index = s.party.find(actor_id)
	add_child(page)
	await _frames(4)
	var stype := int(XDB.rec("Skills", skill_id).get("stypeId", 1))
	page.type_index = maxi(0, page.types().find(stype))
	page.mode = "list"
	if filter_cat != "" and filter_role != "":
		page.toggle_skill_filter("tier", filter_cat)
		page.toggle_skill_filter("role", filter_role)
		await _frames(2)
	elif filter_cat != "":
		page.set_category_filter(filter_cat)
		await _frames(2)
	elif filter_role != "":
		page.toggle_skill_filter("role", filter_role)
		await _frames(2)
	page.index = maxi(0, page.entries().find_custom(func(x): return int(x.id) == skill_id))
	page._refresh()
	await _frames(4)
	if open_tip and page.skin != null and page.skin.card != null:
		page.skin.card.toggle_category_tip()
		await _frames(2)
	if open_state_name != "" and page.skin != null and page.skin.card != null:
		for h in page.skin.card.state_hits():
			if str(h.name) == open_state_name:
				page.skin.card.open_state_popup(int(h.state_id), h.rect, false)
				await _frames(3)
				break
	await _shot(tag)
	page.queue_free()
	await _frames(3)


## 装备页按 Y 展开详情，点开第一个状态名
func _gear_state(tag: String) -> void:
	var sp := T.state(30, [2])
	sp.actor_max_level = 80
	var a := sp.actor(2)
	a.change_level_mv(80)
	var page := XEquipScene.new()
	add_child(page)
	await _frames(4)
	for id in [1377, 1515, 1127, 1124, 1141, 1129, 1400, 1406, 1540, 1559, 1204, 1183, 1182]:  # 详情里带状态名的武器，挑一把穿得上的
		var rec := XGear.template("weapon", id)
		var at := page.slot_view().find_custom(func(x): return XEquipment.fits(a, int(x), rec))
		if at >= 0:
			sp.gear.append(rec)
			page._slot = int(page.slot_view()[at])
			XEquipment.change(sp, a, page._slot, rec)
			break
	page._refresh()
	await _frames(3)
	page.skin.toggle_detail()
	await _frames(6)
	var d: XSkinGearDetail = page.skin.detail
	var hits := d.state_hits()
	if not hits.is_empty():
		d._state_card_host.focus_state(0)
		d._state_card_host.open_state_popup(int(hits[0].state_id), hits[0].rect, false, str(hits[0].turns_override))
	else:
		print("NO STATE ", tag)
	await _shot(tag)
	page.queue_free()
	await _frames(3)


func _set_lv(a: XActor, id: int, lv: int) -> void:
	if not a.skill_ids.has(id):
		a.skill_ids.append(id)
	XSkillMastery._write(a, id, lv, 0.0)


func _battle(tag: String, a: XActor) -> void:
	XMessageBox.auto = true
	var b := XBattleScene.new()
	b.setup(2, true, false, XDB.map(5))
	add_child(b)
	for _i in 600:
		if b.cmd_win != null:
			break
		await get_tree().process_frame
	XMessageBox.auto = false
	await _frames(30)
	if b.cmd_win != null:
		var mi := b.cmd_win.entries.find_custom(func(e): return str(e.get("text", "")) == "魔法")
		if mi >= 0:
			b.cmd_win.select(mi)
		b.cmd_win.active = false
		b.cmd_win.visible = false
	XSkinBattle.help_open = true
	var list: Array = b.logic.battle_skills(a).filter(func(x): return int(x.stypeId) == int(XDB.rec("Skills", 504).stypeId))
	a.mp = float(a.mmp)
	b._active = a
	b._pick_from_list(a, list, false, maxi(0, list.find_custom(func(x): return int(x.id) == 504)))
	await _frames(20)
	await _shot(tag)
	b.queue_free()
	await _frames(4)


func _book(tag: String, actor_id: int, skill_id: int) -> void:
	var bk := XActorBook.new()
	add_child(bk)
	await _frames(4)
	var ids := XActorBook.index_ids()
	var idx := ids.find(actor_id)
	if idx >= 0:
		bk.select(idx)
		bk.ok()
		await _frames(3)
		var si := bk.skill_list.find_custom(func(x): return int(x.id) == skill_id)
		if si >= 0:
			bk.select_skill(si)
		await _frames(3)
	await _shot(tag)
	bk.queue_free()
	await _frames(3)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t893_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	T.switches(true)
	if cast4_shots:
		XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
		XGojo.unlock_override = 1
		for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
			XUiSkin.touch_override = v[3]
			await _win(v[1], v[2])
			for pr in [[181, 11511, "fukong_ult"], [181, 11509, "fukong"], [182, 11543, "miemiezi_dive"], [182, 11544, "miemiezi_slash"], [108, 5689, "nanoha"], [181, 11506, "fukong_passive"], [182, 11550, "miemiezi_passive"], [183, 11701, "reid"]]:
				var aid := int(pr[0])
				var sid := int(pr[1])
				var sp := T.state(108, [aid])
				sp.orb_seed = 893001
				sp.actor_max_level = 80
				var ac := sp.actor(aid)
				ac.change_level_mv(80)
				ac.mastery_group.clear()
				ac.learn_skill(sid)
				XSkillMastery._write(ac, sid, 0, 0.0)
				await _skill("%s_%s" % [v[0], str(pr[2])], sp, aid, sid)
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	if polish_shots:
		XGojo.unlock_override = 1
		for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
			XUiSkin.touch_override = v[3]
			await _win(v[1], v[2])
			var pairs := [
				[18, 195, "195"],
				[93, 7116, "7116"],
				[93, 7128, "7128"],
				[108, 5705, "5705"],
				[1, 4753, "4753"],
				[180, 10641, "10641"],
				[1, 5496, "5496"],
				[177, 10336, "10336"],
			]
			if rework_shots:
				pairs = [
					[76, 10720, "1basic_10720"], [85, 7317, "1basic_7317"],
					[174, 10270, "2fanji_10270"], [101, 5576, "2fanji_5576"],
					[1, 402, "3xuanji_402"], [172, 10230, "3xuanji_10230"],
					[169, 10174, "4tianji_10174"], [99, 8054, "4tianji_8054"],
					[1, 4550, "5heal_4550"], [1, 7164, "5heal_7164"],
					[2, 313, "6revive_313"], [85, 7303, "6revive_7303"],
					[177, 10336, "7support_10336"], [85, 7306, "7support_7306"],
					[2, 222, "3xuanji_222"], [2, 5737, "4tianji_5737"], [2, 7481, "4tianji_7481"],
				]
			for pr in pairs:
				var aid := int(pr[0])
				var sid := int(pr[1])
				var tag_s := str(pr[2])
				var sp := T.state(30, [aid])
				sp.orb_seed = 893001
				sp.actor_max_level = 80
				var ac := sp.actor(aid)
				ac.change_level_mv(80)
				ac.mastery_group.clear()
				ac.learn_skill(sid)
				if sid == 10270:  # 云丝展幅：学了才有「其余」一行
					ac.learn_skill(10276)
				XSkillMastery._write(ac, sid, 0, 0.0)
				await _skill(("%s_%s" if rework_shots else "%s_p_%s") % [v[0], tag_s], sp, aid, sid)
			if rework_shots:
				await _gear_state("%s_8gear_state" % v[0])
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	if step4_shots:
		for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
			XUiSkin.touch_override = v[3]
			await _win(v[1], v[2])
			var s4 := T.state(30, [149, 2, 1, 130, 99])
			s4.orb_seed = 893001
			s4.actor_max_level = 80
			for m in s4.members():
				m.change_level_mv(80)
			# 1. 超震声波（149 祈求者 9963，0 级 0/6 熟练；手机横屏同时验证最长标签行 P3-5 折两行不缩字）
			var a149 := s4.actor(149)
			a149.mastery_group.clear()
			for sid in [9954, 9955, 9956, 9957, 9958, 9959, 9960, 9961, 9962, 9963, 9964, 9965, 9966, 9967]:
				a149.learn_skill(sid)
			XSkillMastery._write(a149, 9963, 0, 0.0)
			await _skill("%s_s4_1_chaozhen" % v[0], s4, 149, 9963)
			# 2. 绿光普照（2 绿司机 504，12 级 10+2，范围「全体」）
			var a2 := s4.actor(2)
			a2.mastery_group.clear()
			_set_lv(a2, 504, 10)
			T.wear(a2, 2, 504)
			await _skill("%s_s4_2_lvguang" % v[0], s4, 2, 504)
			# 3. 多段随机招（1 狗逍遥 1233 万剑归宗）
			var a1 := s4.actor(1)
			a1.mastery_group.clear()
			a1.learn_skill(1233)
			XSkillMastery._write(a1, 1233, 5, 3.0)
			await _skill("%s_s4_3_random_multi" % v[0], s4, 1, 1233)
			# 4. 治疗玄技（130 长崎爽世 5658 和声安抚：玄技 · 治疗 · 全体队友）
			var a130 := s4.actor(130)
			a130.mastery_group.clear()
			for sid in [5657, 5658, 5659, 5660, 5661, 5662]:
				a130.learn_skill(sid)
			XSkillMastery._write(a130, 5658, 6, 1.0)
			await _skill("%s_s4_4_heal" % v[0], s4, 130, 5658)
			# 5. 复活天技（130 长崎爽世 5661 共鸣重奏：天技 · 复活 · 倒下队友）
			XSkillMastery._write(a130, 5661, 4, 2.0)
			await _skill("%s_s4_5_revive" % v[0], s4, 130, 5661)
			# 6. 带三种状态的招（99 小明 8029 阴阳五雷）
			var a99 := s4.actor(99)
			a99.mastery_group.clear()
			a99.learn_skill(8029)
			XSkillMastery._write(a99, 8029, 3, 2.0)
			await _skill("%s_s4_6_yinyang" % v[0], s4, 99, 8029)
			# 7. 阴阳五雷点开「阴五雷蚀」状态说明卡
			await _skill("%s_s4_7_yinyang_state" % v[0], s4, 99, 8029, "", false, "阴五雷蚀")
			# 8. 筛选两组叠用（130 长崎爽世：同时选中「天技」＋「复活」，筛出复活天技并展示新短解释）
			await _skill("%s_s4_8_dual_filter" % v[0], s4, 130, 5661, "tianji", true, "", "revive")
			# 9~11. 原来被截最长的 3 招（7128 水龙、5928 头套给你薅一地、3928 搏命IV），验证完整折行不截断
			var s93 := T.state(30, [93])
			s93.orb_seed = 893001
			s93.actor_max_level = 80
			var a93 := s93.actor(93)
			a93.change_level_mv(80)
			a93.learn_skill(7128)
			await _skill("%s_s4_9_long_7128" % v[0], s93, 93, 7128)
			XState.current = s4
			a99.learn_skill(5928)
			await _skill("%s_s4_10_long_5928" % v[0], s4, 99, 5928)
			a1.learn_skill(3928)
			await _skill("%s_s4_11_long_3928" % v[0], s4, 1, 3928)
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	if sample_only:
		XUiSkin.touch_override = 0
		await _win(1280, 720)
		var s := T.state(30, [149, 2, 99, 31])
		s.orb_seed = 893001
		s.actor_max_level = 80
		for m in s.members():
			m.change_level_mv(80)
		# 1. 超震声波（149 祈求者 9963，0 级，0/6 熟练）
		var a149 := s.actor(149)
		a149.mastery_group.clear()
		for sid in [9954, 9955, 9956, 9957, 9958, 9959, 9960, 9961, 9962, 9963, 9964, 9965, 9966, 9967]:
			a149.learn_skill(sid)
		XSkillMastery._write(a149, 9963, 0, 0.0)
		await _skill("1280_sample_1_chaozhen", s, 149, 9963)
		# 2. 绿光普照（2 绿司机 504，12 级 = 10 +2）
		var a2 := s.actor(2)
		a2.mastery_group.clear()
		_set_lv(a2, 504, 10)
		T.wear(a2, 2, 504)
		await _skill("1280_sample_2_lvguang", s, 2, 504)
		# 3. 阴阳五雷（99 小明 8029，带三种状态：阴阳五雷／阳五雷蚀／阴五雷蚀，3 级 2/6 熟练）
		var a99 := s.actor(99)
		a99.mastery_group.clear()
		a99.learn_skill(8029)
		XSkillMastery._write(a99, 8029, 3, 2.0)
		await _skill("1280_sample_3_yinyang", s, 99, 8029)
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	var lineup := [31, 2, 149, 123, 153]
	for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
		XUiSkin.touch_override = v[3]
		await _win(v[1], v[2])
		var s := T.state(30, lineup)
		s.orb_seed = 893001
		XTianqi._joining = true
		s.add_actor(171)
		XTianqi._joining = false
		s.actor_max_level = 80
		for m in s.members():
			m.change_level_mv(80)
		# 1. 普攻（171 伏黑甚尔 10216 游云 / 10217 万里锁 / 10219 天逆鉾，功法页含普攻/玄技/天技筛选）
		var a171 := s.actor(171)
		for sid in [10216, 10217, 10219, 10220, 10221]:
			a171.learn_skill(sid)
		await _skill("%s_1_basic" % v[0], s, 171, 10216)
		# 2. 凡技 + 点击标签弹出短解释（2 绿司机 161 奥义·大绿帽术）
		var a2 := s.actor(2)
		a2.mastery_group.clear()
		_set_lv(a2, 102, 10)
		_set_lv(a2, 161, 8)
		_set_lv(a2, 504, 10)
		_set_lv(a2, 313, 6)
		T.wear(a2, 3, 504)
		await _skill("%s_2_fanji_tip" % v[0], s, 2, 161, "", true)
		# 3. 玄技 + 筛选条选中「玄技」+ 13 级极限·绿光普照
		await _skill("%s_3_xuanji_filter" % v[0], s, 2, 504, "xuanji", false)
		# 4. 天技 + 最长标签行（149 祈求者 9963 超震声波：天技 · 随机 · 物理/魔法 · 火焰/寒冰/雷电，多技能角色＋筛选条）
		var a149 := s.actor(149)
		for sid in [9954, 9955, 9956, 9957, 9958, 9959, 9960, 9961, 9962, 9963, 9964, 9965, 9966, 9967]:
			a149.learn_skill(sid)
		await _skill("%s_4_tianji_longest" % v[0], s, 149, 9963, "", true)
		# 5. 治疗（31 露茜 623 治愈之歌，展示治疗省略伤害/元素）
		var a31 := s.actor(31)
		for sid in [622, 623, 625, 742, 825]:
			a31.learn_skill(sid)
		await _skill("%s_5_heal" % v[0], s, 31, 623)
		# 6. 复活（31 露茜 622 复苏之歌，展示复活省略伤害/元素）
		await _skill("%s_6_revive" % v[0], s, 31, 622)
		# 7. 辅助（123 南宫恨·武道 6034 绵指扣穴，多技能角色＋筛选条）
		var a123 := s.actor(123)
		for sid in [6029, 6030, 6031, 6032, 6033, 6034, 6035, 6036, 6037, 6038, 6039]:
			a123.learn_skill(sid)
		await _skill("%s_7_support" % v[0], s, 123, 6034)
		# 8. 全元素最长标（153 惠惠 10007 真·爆裂魔法）
		var a153 := s.actor(153)
		a153.learn_skill(10006)
		a153.learn_skill(10007)
		a153.learn_skill(10008)
		await _skill("%s_8_allelem" % v[0], s, 153, 10007)
		# 9. 战斗选招面板（角标＋说明卡）
		await _battle("%s_9_battle" % v[0], a2)
		# 10. 人物图鉴技能详情（149 祈求者 9963）
		await _book("%s_10_book" % v[0], 149, 9963)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
