extends Node
## T956 心法、转换书、小药丸选中就看得到效果：专项测试。
## 覆盖：
## 1. 全量 87 件非 code 43 走公共事件的秘籍逐件断言：均能解析真实效果（查不到名单为空）、复用 T954 技能面板口径与折叠展开、
##    无旧兑换句／过时提示、多招全列、26 件固定角色心法写明适用角色、3103~3105 保留 T961 原来路说明；
## 2. 走真实使用入口（XItemScene -> 点使用 -> 选人／直用 -> MVInterpreter 跑完公共事件）抽 20 件覆盖全部七大类，
##    断言实际学会的技能与卡面所写完全一致；
## 3. UI 行为：选人书先看完整说明、点「使用」再展开选角色栏；固定角色心法不弹选角色、直接触发；长卡 Y 详情展开收起；
##    电脑 1280×720 与手机横屏 1560×720（2340×1080）版面正常；
## 4. 西游档零变动 + 回退开关 BOOK_DEFER_TARGETS = false 反证 + 属性／道具收益项一行一条格式验证。
const TestEnv := preload("res://tests/xiyou_test_env.gd")

var results: Array = []


class CEHost extends Node:
	var answers: Array = []
	var toasts: Array = []
	var messages: Array = []

	func toast(text: String) -> void:
		toasts.append(text)
		XToast.show_text(text)

	func show_message(msg: Dictionary):
		messages.append(msg)
		if msg.has("choices"):
			var idx := int(answers.pop_front()) if not answers.is_empty() else 0
			return idx
		return 0

	func character(_a, _b):
		return null

	func refresh_events() -> void:
		pass


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(1200))
	return ok


func frames(n := 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _key(kc: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = kc
	e.physical_keycode = kc
	e.pressed = true
	return e


func _act(action: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


func _state(tianqi := true, party: Array = [1, 8, 9, 10, 11]) -> XState:
	var s := XState.new_game(3, 1, party)
	XState.current = s
	if tianqi:
		s.flags["tianqi"] = {"rules": 1, "difficulty": "zhengdao", "line": "plague"}
	for m in s.members():
		m.change_level_mv(40)
		m.recover_all()
	return s


func _cat_index(sym: String) -> int:
	for i in XShop.CATEGORIES.size():
		if str(XShop.CATEGORIES[i][1]) == sym:
			return i
	return 0


func _select_item(page: XItemScene, item_id: int) -> bool:
	var rec := XDB.rec("Items", item_id)
	var sym := "keyItem" if int(rec.get("itypeId", 1)) == 2 else "item"
	page._cat = _cat_index(sym)
	page._mode = "list"
	var entries := page.entries()
	var idx := entries.find_custom(func(e): return int(e.rec.get("id", 0)) == item_id)
	if idx < 0:
		return false
	page._index = idx
	page._refresh()
	return true


func _collect_87_ids() -> Array[int]:
	var ids: Array[int] = []
	var tbl = XDB.table("Items")
	for it in tbl:
		if not (it is Dictionary):
			continue
		var iid := int(it.get("id", 0))
		if iid <= 0 or XSkinItemPage._learns(it):
			continue
		if XTianqiSecrets.item_effective(null, it) >= 0:
			ids.append(iid)
	for iid in [3101, 3102, 3103, 3104, 3105]:
		var rec := XDB.rec("Items", iid)
		if not rec.is_empty() and XTianqiSecrets.item_effective(null, rec) >= 0 and not ids.has(iid):
			ids.append(iid)
	ids.sort()
	return ids


func _card_all_text(d: Dictionary) -> String:
	var parts := [str(d.get("title", "")), str(d.get("subtitle", "")), str(d.get("desc", ""))]
	for sec in d.get("sections", []):
		parts.append(str(sec.get("title", "")))
		for kv in sec.get("kv_rows", []):
			parts.append("%s:%s" % [str(kv.get("label", "")), str(kv.get("text", ""))])
		for r in sec.get("rows", []):
			parts.append(str(r.get("text", "")))
	return "|".join(PackedStringArray(parts))


func _plan_skill_ids(plan: Dictionary) -> Array[int]:
	var out: Array[int] = []
	match str(plan.get("kind", "")):
		"conversion", "direct":
			for x in plan.get("skills", []):
				if not out.has(int(x)):
					out.append(int(x))
		"random":
			for o in plan.get("outcomes", []):
				if not out.has(int(o.sid)):
					out.append(int(o.sid))
		"mastery":
			for x in plan.get("tiers", []):
				if not out.has(int(x)):
					out.append(int(x))
		"choice":
			for r in plan.get("routes", []):
				for l in r.get("learns", []):
					if not out.has(int(l.sid)):
						out.append(int(l.sid))
	return out


## 1. 全量 87 件逐件断言：有效果、无查不到、复用面板口径、无旧话、固定角色写明是谁、3103~3105 不动 T961 来路
func _test_all_87_items() -> void:
	_state(true)
	var ids := _collect_87_ids()
	check("count_exact_87", ids.size() == 87, ids.size())
	var missing_plan := []
	var bad_card := []
	var bad_fixed := []
	var stale_words := ["需要50个心法", "需要100个心法", "可以转换你的五行伤害", "激发人体极限的小药丸子", "伤害公式："]
	var fixed_cnt := 0
	for iid in ids:
		var rec := XDB.rec("Items", iid)
		var is_ce := XTianqiSkinShow.is_ce_book(rec)
		var plan := XTianqiSkinShow.ce_book_plan(rec)
		if not is_ce or plan.is_empty():
			missing_plan.append([iid, str(rec.get("name", "")), is_ce])
			continue
		var d := XSkinItemPage.card_data(rec, false)
		var secs: Array = d.get("sections", [])
		var all_txt := _card_all_text(d)
		var has_skill_content := secs.size() >= 2
		if has_skill_content:
			for si in range(1, secs.size()):
				var sdict: Dictionary = secs[si]
				if (sdict.get("kv_rows", []) as Array).is_empty() and (sdict.get("rows", []) as Array).is_empty():
					has_skill_content = false
		var has_stale := false
		for w in stale_words:
			if all_txt.contains(w):
				has_stale = true
		var sids := _plan_skill_ids(plan)
		var all_names_shown := not sids.is_empty()
		if str(plan.kind) != "mastery":
			for sid in sids:
				var snm := str(XDB.rec("Skills", sid).get("name", ""))
				if snm != "" and not all_txt.contains(snm):
					all_names_shown = false
		else:
			if (secs[1].get("kv_rows", []) as Array).size() != 5:
				all_names_shown = false
		if not bool(d.get("fold", false)) or not has_skill_content or has_stale or not all_names_shown:
			bad_card.append([iid, str(rec.get("name", "")), d.get("fold"), secs.size(), has_skill_content, has_stale, all_names_shown, all_txt.left(200)])
		# 固定角色心法（scope 0）必须写明是谁
		if int(rec.get("scope", 0)) == 0:
			fixed_cnt += 1
			var aid := int(plan.get("fixed_actor", 0))
			var who := str(XDB.rec("Actors", aid).get("name", "")) if aid > 0 else ""
			if aid <= 0 or who == "" or not str(d.get("desc", "")).contains("仅限「%s」" % who):
				bad_fixed.append([iid, aid, who, d.get("desc", "")])
	check("all_87_have_effect_zero_unparsed", missing_plan.is_empty(), missing_plan)
	check("all_87_card_format_and_skills_ok", bad_card.is_empty(), bad_card.slice(0, 6))
	check("all_26_fixed_actor_named", fixed_cnt == 26 and bad_fixed.is_empty(), [fixed_cnt, bad_fixed])

	# T961 保护：3103、3104、3105 保留 rec.description 与 rec.note 里的来源句不动
	var bad_t961 := []
	for iid in [3103, 3104, 3105]:
		var rec := XDB.rec("Items", iid)
		var d := XSkinItemPage.card_data(rec, false)
		var src_from_note := XTianqiSkinShow._note_source_line(rec)
		var txt := _card_all_text(d)
		if str(d.get("desc", "")) != str(rec.get("description", "")).strip_edges():
			bad_t961.append([iid, "desc_changed", d.get("desc", ""), rec.get("description", "")])
		if src_from_note != "" and not txt.contains(src_from_note):
			bad_t961.append([iid, "source_missing", src_from_note])
	check("t961_higher_conv_source_untouched", bad_t961.is_empty(), bad_t961)


## 走真实使用入口（XItemScene -> 点使用 -> 选人／直用 -> MVInterpreter 跑公共事件），返回新增技能 ID 列表
func _real_use_item(s: XState, iid: int, actor_idx: int, choices: Array = []) -> Dictionary:
	s.gain_item(iid, 1)
	var rec := XDB.rec("Items", iid)
	var scope := int(rec.get("scope", 0))
	var target_actor: XActor = null
	var plan := XTianqiSkinShow.ce_book_plan(rec)
	if scope == 0 and int(plan.get("fixed_actor", 0)) > 0:
		target_actor = s.actor(int(plan.fixed_actor))
	else:
		target_actor = s.members()[actor_idx]
	var before_skills: Array = target_actor.skill_ids.duplicate()
	var cnt0 := s.item_count(iid)
	s.clear_common_event()
	var page := XItemScene.new()
	add_child(page)
	await frames(3)
	var sel_ok := _select_item(page, iid)
	await frames(1)
	var targets_hidden_in_list := not page.skin.targets.visible
	page.skin._on_card_button(0)
	await frames(1)
	var entered_actor := page._mode == "actor"
	if scope in [7, 8, 9, 10, 11]:
		page._actor = actor_idx
		page._use()
	var ce_id := s.peek_common_event()
	var went_map := page.to_map
	page.queue_free()
	await frames(2)
	var skipped := []
	if ce_id > 0:
		var ce := XDB.rec("CommonEvents", ce_id)
		var host := CEHost.new()
		host.answers = choices.duplicate()
		add_child(host)
		s.clear_common_event()
		var interp := MVInterpreter.new(host, 4, 0, ce.list)
		await interp.run()
		skipped = interp.skipped.duplicate()
		host.queue_free()
		await frames(1)
	var gained: Array[int] = []
	for sid in target_actor.skill_ids:
		if not before_skills.has(sid):
			gained.append(int(sid))
	var lost: Array[int] = []
	for sid in before_skills:
		if not target_actor.skill_ids.has(sid):
			lost.append(int(sid))
	return {
		"sel_ok": sel_ok, "targets_hidden": targets_hidden_in_list, "entered_actor": entered_actor,
		"consumed": s.item_count(iid) == cnt0 - 1, "ce_id": ce_id, "went_map": went_map,
		"gained": gained, "lost": lost, "skipped": skipped, "actor": target_actor,
	}


## 2. 抽 20 件覆盖七大类走真实使用入口，断言实际得到的技能与卡面完全一致
func _test_20_real_use() -> void:
	# 20 件列表：{id, name, scope, party, actor_idx, actor_id, pre, choices, want_any_of（每项为合法 gained 技能集合）}
	var cases := [
		# 元素转换书 ×4（老火、改名自然、新水、高阶虚空）
		{"id": 1035, "want": [[5068]]},
		{"id": 1039, "want": [[5072]]},
		{"id": 3101, "want": [[11201]]},
		{"id": 3103, "want": [[11203]]},
		# 暴爽秘籍+ ×1
		{"id": 783, "pre": [2747], "want": [[2753]]},
		# 小药丸 ×2（随机 90% 弯道超车 / 10% 遥遥领先，结果必落在卡面列出的两招之一）
		{"id": 1043, "pre": [1240], "want": [[5091], [5095]]},
		{"id": 1046, "pre": [1244], "want": [[5094], [5098]]},
		# 前置双招技能书 ×3（均同时学会 2 招）
		{"id": 1209, "pre": [3182], "want": [[3178, 3184]]},
		{"id": 1216, "pre": [3677], "want": [[3680, 3681]]},
		{"id": 1226, "pre": [3669], "want": [[3672, 3673]]},
		# 通用心法 ×3（正/逆/邪；含 1364 邪练同时学 2 招）
		{"id": 1351, "choices": [0], "want": [[4654]]},
		{"id": 1359, "choices": [2], "want": [[4680]]},
		{"id": 1364, "pre": [3673], "choices": [2], "want": [[4510, 4693]]},
		# 固定角色专属心法 ×4（scope 0 直用；含双招／三招）
		{"id": 1368, "fixed": 1, "pre": [3632], "choices": [0], "want": [[4723, 4748]]},
		{"id": 1375, "fixed": 99, "choices": [1], "want": [[4745]]},
		{"id": 1381, "fixed": 30, "pre": [3581], "choices": [0], "want": [[4901, 4920]]},
		{"id": 1390, "fixed": 33, "pre": [675, 676], "choices": [0], "want": [[6918, 6921, 6922]]},
		# 精通技能书 ×3（1876 逐星、1881 启封修后实学 5214、1899 逐星）
		{"id": 1876, "want": [[5189]]},
		{"id": 1881, "want": [[5214]]},
		{"id": 1899, "want": [[5299]]},
	]
	check("real_use_sample_is_20", cases.size() == 20, cases.size())
	for c in cases:
		var iid: int = c.id
		var fixed_aid: int = int(c.get("fixed", 0))
		var party := [fixed_aid, 8, 9, 10, 11] if fixed_aid > 0 else [8, 9, 10, 11, 1]
		var s := _state(true, party)
		s.set_variable(5, 0)   # 非副本态（小药丸检查 var[5] == 0）
		var target: XActor = s.actor(fixed_aid) if fixed_aid > 0 else s.members()[0]
		# 清掉可能已有的目标技能与前置，保证净新增干净
		for pre_id in c.get("pre", []):
			target.learn_skill(int(pre_id))
		var rec := XDB.rec("Items", iid)
		var plan := XTianqiSkinShow.ce_book_plan(rec)
		var card := XSkinItemPage.card_data(rec, false)
		var card_txt := _card_all_text(card)
		var res := await _real_use_item(s, iid, 0, c.get("choices", []))
		var gained: Array = res.gained.duplicate()
		gained.sort()
		var matched := false
		for w in c.want:
			var ws: Array = (w as Array).duplicate()
			ws.sort()
			if gained == ws:
				matched = true
		var plan_sids := _plan_skill_ids(plan)
		var in_plan := not gained.is_empty() and gained.all(func(g): return plan_sids.has(int(g)))
		var shown_on_card := not gained.is_empty() and gained.all(func(g):
			var snm := str(XDB.rec("Skills", int(g)).get("name", ""))
			return card_txt.contains(snm) or (str(plan.kind) == "mastery" and card_txt.contains("1★")))
		var scope_ok := (not bool(res.entered_actor)) if fixed_aid > 0 else bool(res.entered_actor)
		var ok := bool(res.sel_ok) and bool(res.targets_hidden) and scope_ok and bool(res.consumed) and bool(res.went_map) and matched and in_plan and shown_on_card
		check("real_use_%d" % iid, ok, {
			"gained": gained, "want": c.want, "in_plan": in_plan, "shown": shown_on_card,
			"scope_ok": scope_ok, "consumed": res.consumed, "ce": res.ce_id, "skipped": res.skipped,
		})

	# 额外验证 1876 连续 5 次使用完整升级 1★→5★ 且与卡面 5 档一一对应
	var sm := _state(true, [8, 9, 10, 11, 1])
	var want_chain := [5189, 5190, 5191, 5192, 5193]
	var got_chain := []
	for step_i in 5:
		var r := await _real_use_item(sm, 1876, 0)
		got_chain.append(int(r.gained[0]) if not r.gained.is_empty() else -1)
	check("mastery_1876_full_5_tiers", got_chain == want_chain, [got_chain, want_chain])

	# 额外验证 1351 通用心法正／逆／邪三路都能真实切换
	var sx := _state(true, [8, 9, 10, 11, 1])
	var got_routes := []
	for ci in 3:
		var r := await _real_use_item(sx, 1351, 0, [ci])
		got_routes.append(int(r.gained[0]) if not r.gained.is_empty() else -1)
	check("xinfa_1351_all_3_routes_real", got_routes == [4654, 4655, 4656], got_routes)


## 2B. T956 返修 1：四处原版 CE 修复（1881/1378/1359/1386）真实使用断言＋西游/开关反证＋折行＋4654＋小药丸差档
func _test_r1_fixes() -> void:
	# (1) 1881 穿心枪术精通（CE 1167）：0★学 5214 不学 5204、不误删已有 5204，再吃升 5215
	var s1 := _state(true, [8, 9, 10, 11, 1])
	s1.members()[0].learn_skill(5204)
	var r1a := await _real_use_item(s1, 1881, 0)
	var r1b := await _real_use_item(s1, 1881, 0)
	check("r1_ce1167_1881_learns_5214_keeps_5204_upgrades_5215",
		r1a.gained == [5214] and s1.members()[0].skill_ids.has(5204) and not r1a.lost.has(5204)
		and r1b.gained == [5215] and r1b.lost == [5214],
		[r1a.gained, r1a.lost, r1b.gained, r1b.lost, s1.members()[0].skill_ids.has(5204)])

	# (2) 1378 心法:望舒御月（CE 1080）：邪练学 4804＋4811，不误学 4803，不误删无关招 488
	var s2 := _state(true, [10, 8, 9, 11, 1])
	var meina := s2.actor(10)
	meina.learn_skill(3644)
	meina.learn_skill(488)
	var r2 := await _real_use_item(s2, 1378, 0, [2])
	var g2: Array = r2.gained.duplicate()
	g2.sort()
	check("r1_ce1080_1378_evil_learns_4804_not_4803",
		g2 == [4804, 4811] and not meina.skill_ids.has(4803) and meina.skill_ids.has(488) and not meina.skill_ids.has(3644),
		[g2, r2.lost, meina.skill_ids.has(4803), meina.skill_ids.has(488)])

	# (3) 1359 心法:天魔法（CE 1011）：切逆练/邪练清旧天魔法(4678/4679)且绝不误删圣龙图(4675)
	var s3 := _state(true, [8, 9, 10, 11, 1])
	var a3: XActor = s3.members()[0]
	a3.learn_skill(4675)  # 圣龙图正练（原版 CE 1011 逆/邪练循环会误删！）
	a3.learn_skill(4678)  # 天魔法正练
	var r3a := await _real_use_item(s3, 1359, 0, [1])
	var r3b := await _real_use_item(s3, 1359, 0, [2])
	check("r1_ce1011_1359_forgets_self_keeps_4675",
		r3a.gained == [4679] and r3a.lost == [4678] and a3.skill_ids.has(4675)
		and r3b.gained == [4680] and r3b.lost == [4679] and a3.skill_ids.has(4675),
		[r3a.gained, r3a.lost, r3b.gained, r3b.lost, a3.skill_ids.has(4675)])

	# (4) 1386 心法:九日余晖（CE 1336）：正练只学 6901、保留 2199、不误学逆练 6904；逆练才换 6902+6904
	var s4 := _state(true, [59, 8, 9, 10, 11])
	var dayi := s4.actor(59)
	dayi.learn_skill(2199)
	var r4a := await _real_use_item(s4, 1386, 0, [0])
	var ok4a: bool = r4a.gained == [6901] and r4a.lost.is_empty() and dayi.skill_ids.has(2199) and not dayi.skill_ids.has(6904)
	var r4b := await _real_use_item(s4, 1386, 0, [1])
	var g4b: Array = r4b.gained.duplicate()
	g4b.sort()
	check("r1_ce1336_1386_zheng_keeps_2199_no_6904",
		ok4a and g4b == [6902, 6904] and r4b.lost == [2199],
		[ok4a, r4a.gained, r4a.lost, g4b, r4b.lost])

	# (5) 西游档与开关回退反证：4 处 CE 在西游档和 CE_BOOK_FIXES=false 时保持原版不变
	XTianqiSecrets.CE_BOOK_FIXES = false
	var ce1167_off := JSON.stringify(XDB.rec("CommonEvents", 1167))
	var ce1080_off := JSON.stringify(XDB.rec("CommonEvents", 1080))
	var ce1011_off := JSON.stringify(XDB.rec("CommonEvents", 1011))
	var ce1336_off := JSON.stringify(XDB.rec("CommonEvents", 1336))
	XTianqiSecrets.CE_BOOK_FIXES = true
	check("r1_ce_fixes_rollback_restores_original",
		ce1167_off.contains("learnSkill(5204)") and ce1011_off.contains("4675") and not ce1080_off.contains("4804") and ce1336_off.contains("6904"))
	_state(false)
	var ce1167_w := JSON.stringify(XDB.rec("CommonEvents", 1167))
	var ce1080_w := JSON.stringify(XDB.rec("CommonEvents", 1080))
	var ce1011_w := JSON.stringify(XDB.rec("CommonEvents", 1011))
	check("r1_ce_fixes_west_unchanged",
		ce1167_w.contains("learnSkill(5204)") and ce1011_w.contains("4675") and not ce1080_w.contains("4804"))

	# (6) 4654 嘤元经正练写全 6 招，不含「等技能」
	_state(true)
	var txt1351 := _card_all_text(XSkinItemPage.card_data(XDB.rec("Items", 1351), false))
	var all6 := ["火球术", "冰刺术", "土锥术", "风旋术", "电球术", "风旋术*秘"].all(func(nm): return txt1351.contains(nm))
	check("r1_4654_all_6_skills_explicit", all6 and not txt1351.contains("等技能"), txt1351)

	# (7) 小药丸四阶：弯道超车(3/2,4/2,5/3,6/3) vs 遥遥领先(5/3,6/3,8/5,9/5) 数值拉开且分开展示
	var pill_specs := [
		[1043, "伤害 +3%", "最大生命 +2%", "伤害 +5%", "最大生命 +3%"],
		[1044, "伤害 +4%", "最大生命 +2%", "伤害 +6%", "最大生命 +3%"],
		[1045, "伤害 +5%", "最大生命 +3%", "伤害 +8%", "最大生命 +5%"],
		[1046, "伤害 +6%", "最大生命 +3%", "伤害 +9%", "最大生命 +5%"],
	]
	var bad_pills := []
	for ps in pill_specs:
		var pt := _card_all_text(XSkinItemPage.card_data(XDB.rec("Items", int(ps[0])), false))
		for k in range(1, 5):
			if not pt.contains(str(ps[k])):
				bad_pills.append([ps[0], ps[k]])
	check("r1_pills_4_tiers_distinct_values", bad_pills.is_empty(), bad_pills)

	# (8) XSkinText 启封折行：属性项(名+数)不拆、短引号名不拆
	var f := XUiSkin.font("body")
	var fs := XUiSkin.FS_AUX_MAX
	var wrap_cases := [
		["伤害 +3%，最大生命 +2%，最大魔法 +2%，物攻 +2%，物抗 +2%，魔攻 +2%，魔抗 +2%，敏捷 +2%",
			["伤害 +3%", "最大生命 +2%", "最大魔法 +2%", "物攻 +2%", "物抗 +2%", "魔攻 +2%", "魔抗 +2%", "敏捷 +2%"]],
		["效果　随机 90%「弯道超车I」／10%「遥遥领先I」",
			["「弯道超车I」", "「遥遥领先I」"]],
		["「火球术」、「冰刺术」、「土锥术」、「风旋术」、「电球术」、「风旋术*秘」伤害 +12%",
			["「火球术」", "「冰刺术」", "「土锥术」", "「风旋术」", "「电球术」", "「风旋术*秘」", "伤害 +12%"]],
	]
	var bad_wrap := []
	for wc in wrap_cases:
		var text: String = wc[0]
		var atoms: Array = wc[1]
		for w_px in [190, 210, 230, 250, 270, 290, 310, 330]:
			var lines := XSkinText.wrap_lines(text, f, fs, float(w_px))
			var joined := "\n".join(PackedStringArray(lines))
			for atom in atoms:
				if not joined.contains(str(atom)):
					bad_wrap.append([w_px, atom, lines])
	check("r1_wrap_no_split_stat_item_or_quote", bad_wrap.is_empty(), bad_wrap.slice(0, 5))


## 3. UI 交互与双端布局（1280×720 电脑 + 1560×720 手机横屏；Y 详情展开／收回；选人栏延迟展开）
func _test_ui_layout_and_fold() -> void:
	var s := _state(true, [1, 8, 9, 10, 11])
	for iid in [1351, 1035, 1043, 1209, 1368, 1876, 3103]:
		s.gain_item(iid, 1)
	var page := XItemScene.new()
	add_child(page)
	await frames(4)
	var sk := page.skin
	for vp in [["1280", Vector2(1280, 720), 0], ["phone_2340", Vector2(1560, 720), 1]]:
		var tag: String = vp[0]
		XUiSkin.touch_override = int(vp[2])
		sk.layout.view_override = vp[1]
		sk.relayout()
		await frames(2)
		var bad := []
		for iid in [1351, 1035, 1043, 1209, 1368, 1876, 3103]:
			_select_item(page, iid)
			await frames(2)
			var c := sk.card
			var has_use := c.buttons.size() == 1 and str(c.buttons[0].get("text", "")) == "使用"
			if sk.targets.visible or c.reserve_bottom != 0.0 or not has_use or not c.fold or c.sections.size() < 2:
				bad.append([iid, sk.targets.visible, c.reserve_bottom, has_use, c.fold, c.sections.size()])
		check("ui_layout_" + tag, bad.is_empty(), bad)
	# 点「使用」后 1351 展开「选角色」栏；1368 含 6 招可 Y 展开滚动
	XUiSkin.touch_override = 0
	sk.layout.view_override = Vector2(1280, 720)
	sk.relayout()
	_select_item(page, 1351)
	await frames(2)
	sk._on_card_button(0)
	await frames(2)
	check("ui_1351_use_opens_targets", page._mode == "actor" and sk.targets.visible and sk.targets.title == "选角色" and bool(sk.targets.rows[0].get("no_bar", false)))
	page._cancel()
	await frames(1)
	# 1368 醉梦逍遥（3 路 6 招，必然超长走 Y 详情展开）
	_select_item(page, 1368)
	await frames(2)
	var c := sk.card
	check("ui_1368_can_expand", c.fold and c.can_expand(), [c.fold, c.can_expand(), c.natural_height(c.size.x), c.size.y])
	var idx0 := page._index
	c._input(_key(KEY_Y))
	await frames(2)
	check("ui_1368_y_opens_and_blocks_list", c.expanded)
	page._unhandled_input(_act("ui_right"))
	check("ui_1368_expanded_blocks_move", page._index == idx0)
	c._input(_act("ui_cancel"))
	await frames(2)
	check("ui_1368_cancel_closes", not c.expanded and page._mode == "list")
	XUiSkin.touch_override = -1
	page.queue_free()
	await frames(2)


## 4. 西游档零变动 + 回退开关 BOOK_DEFER_TARGETS = false + 通用属性／道具收益项测试
func _test_west_rollback_and_gains() -> void:
	# 西游档：is_ce_book 为 false，card_data 不改写 1351／1035
	var sx := _state(false)
	sx.gain_item(1351, 1)
	sx.gain_item(1035, 1)
	var r1351 := XDB.rec("Items", 1351)
	check("west_is_ce_book_false", not XTianqiSkinShow.is_ce_book(r1351))
	var dx := XSkinItemPage.card_data(r1351, false)
	check("west_card_untouched", not bool(dx.get("fold", false)) and str(dx.get("desc", "")).contains("心法秘籍") and (dx.get("sections", []) as Array).size() <= 1, dx)
	var old_page := XItemScene.new()
	add_child(old_page)
	await frames(2)
	check("west_no_skin", old_page.skin == null)
	old_page.queue_free()
	await frames(2)

	# 启封关 BOOK_DEFER_TARGETS：退回旧版面（不折、不改 desc、选人栏直接露在 list 态）
	var s := _state(true)
	s.gain_item(1351, 1)
	s.gain_item(1035, 1)
	XSkinItemPage.BOOK_DEFER_TARGETS = false
	var dr := XSkinItemPage.card_data(XDB.rec("Items", 1351), false)
	check("rollback_card_untouched", not bool(dr.get("fold", false)) and str(dr.get("desc", "")).contains("心法秘籍"), dr)
	var pr := XItemScene.new()
	add_child(pr)
	await frames(3)
	_select_item(pr, 1351)
	await frames(2)
	check("rollback_list_shows_targets", pr.skin.targets.visible and not pr.skin.card.fold)
	XSkinItemPage.BOOK_DEFER_TARGETS = true
	pr.queue_free()
	await frames(2)

	# 属性／道具收益（_extract_gains 一项一行写数）
	var fake_lst := [
		{"code": 317, "indent": 0, "parameters": [0, 1, 2, 0, 0, 50]},   # 物理攻击 +50
		{"code": 125, "indent": 0, "parameters": [0, 0, 200]},           # 精魂 +200
		{"code": 126, "indent": 0, "parameters": [188, 0, 0, 3]},        # 魂灯 ×3
		{"code": 126, "indent": 0, "parameters": [9999, 0, 0, 1]},       # 自身退还应过滤
	]
	var gains := XTianqiSkinShow._extract_gains(fake_lst, 9999)
	check("gains_one_per_line",
		gains.size() == 3
		and str(gains[0].label) == "物理攻击" and str(gains[0].text) == "+50"
		and str(gains[1].label) == "精魂" and str(gains[1].text) == "+200"
		and str(gains[2].label) == "道具" and str(gains[2].text).contains("×3"),
		gains)


func _run() -> void:
	TestEnv.isolate("xiyou_t956_ce_book_bag")
	XUiSkin.ENABLED = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	_test_all_87_items()
	await _test_20_real_use()
	await _test_r1_fixes()
	await _test_ui_layout_and_fold()
	await _test_west_rollback_and_gains()
	XUiSkin.motion_override = -1
	XUiSkin.touch_override = -1
	XState.current = null
	for pl in XSound._players:
		if is_instance_valid(pl):
			pl.stop()
			pl.stream = null
	await frames(3)
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
