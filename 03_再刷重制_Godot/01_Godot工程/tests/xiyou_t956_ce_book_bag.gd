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
	var toasts := []
	if ce_id > 0:
		var ce := XDB.rec("CommonEvents", ce_id)
		var host := CEHost.new()
		host.answers = choices.duplicate()
		add_child(host)
		s.clear_common_event()
		var interp := MVInterpreter.new(host, 4, 0, ce.list)
		interp.common_id = ce_id
		await interp.run()
		skipped = interp.skipped.duplicate()
		toasts = host.toasts.duplicate()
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
		"gained": gained, "lost": lost, "skipped": skipped, "toasts": toasts, "actor": target_actor,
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

	# (3) 1359 心法:天魔法（CE 1011）：先正练学 4678，再切逆练/邪练清旧天魔法(4678/4679)且绝不误删圣龙图(4675)
	var s3 := _state(true, [8, 9, 10, 11, 1])
	var a3: XActor = s3.members()[0]
	a3.learn_skill(4675)  # 圣龙图正练（原版 CE 1011 逆/邪练循环会误删！）
	var r3z := await _real_use_item(s3, 1359, 0, [0])
	var r3a := await _real_use_item(s3, 1359, 0, [1])
	var r3b := await _real_use_item(s3, 1359, 0, [2])
	check("r1_ce1011_1359_forgets_self_keeps_4675",
		r3z.gained == [4678] and r3a.gained == [4679] and r3a.lost == [4678] and a3.skill_ids.has(4675)
		and r3b.gained == [4680] and r3b.lost == [4679] and a3.skill_ids.has(4675),
		[r3z.gained, r3a.gained, r3a.lost, r3b.gained, r3b.lost, a3.skill_ids.has(4675)])

	# (4) 1386 心法:九日余晖（CE 1336）：正练只学 6901、保留 2199、不误学逆练 6904；逆练清 6901 并换 6902+6904
	var s4 := _state(true, [59, 8, 9, 10, 11])
	var dayi := s4.actor(59)
	dayi.learn_skill(2199)
	var r4a := await _real_use_item(s4, 1386, 0, [0])
	var ok4a: bool = r4a.gained == [6901] and r4a.lost.is_empty() and dayi.skill_ids.has(2199) and not dayi.skill_ids.has(6904)
	var r4b := await _real_use_item(s4, 1386, 0, [1])
	var g4b: Array = r4b.gained.duplicate()
	g4b.sort()
	var l4b: Array = r4b.lost.duplicate()
	l4b.sort()
	check("r1_ce1336_1386_zheng_keeps_2199_no_6904",
		ok4a and g4b == [6902, 6904] and l4b == [2199, 6901] and not dayi.skill_ids.has(6901),
		[ok4a, r4a.gained, r4a.lost, g4b, l4b])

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
			["伤害 +3%", "最大生命 +2%", "最大魔法 +2%", "物攻 +2%", "物抗 +2%", "魔攻 +2%", "魔抗 +2%", "行动速度 +2%"]],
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


## 直接运行心法 CE 一步（模拟切路，同时验证 common_id 与非 common_id 都能命中通用规则）
func _run_xinfa_ce(s: XState, iid: int, ce_id: int, actor: XActor, choice: int, pass_common_id := true) -> Dictionary:
	s.item_target_actor_id = actor.actor_id
	s.gain_item(iid, 1)
	var cnt0 := s.item_count(iid)
	s.gain_item(iid, -1)
	var ce := XDB.rec("CommonEvents", ce_id)
	var host := CEHost.new()
	host.answers = [choice]
	add_child(host)
	var interp := MVInterpreter.new(host, 4, 0, ce.list)
	if pass_common_id:
		interp.common_id = ce_id
	await interp.run()
	var toasts := host.toasts.duplicate()
	host.queue_free()
	return {"toasts": toasts, "consumed": s.item_count(iid) == cnt0 - 1, "cnt": s.item_count(iid), "cnt0": cnt0}


## 2C. T956 返修 2：41 件心法全量 6 步切换（正→逆→邪→正→邪→逆）＋原招还原＋别处同号招不丢＋存读档＋1386 门槛＋精通 5★＋折行 P3-1＋西游/开关反证
func _test_r2_xinfa_and_mastery() -> void:
	_state(true)
	XTianqiSecrets._ensure_index()
	var xmap: Dictionary = XTianqiSecrets._ce_item_info.get("_xinfa_ces", {})
	var ids := _collect_87_ids()
	var xinfa_items: Array[int] = []
	for iid in ids:
		var plan := XTianqiSkinShow.ce_book_plan(XDB.rec("Items", iid))
		if str(plan.get("kind", "")) == "choice":
			xinfa_items.append(iid)
	check("r2_xinfa_count_41", xinfa_items.size() == 41, xinfa_items.size())

	# (1) 全部 41 件心法逐件走 正→逆→邪→正→邪→逆，每步断言身上恰好是这一路（不含另两路、被替原招切走还回）
	var seq := [0, 1, 2, 0, 2, 1]
	var bad_41 := []
	for idx_i in xinfa_items.size():
		var iid: int = xinfa_items[idx_i]
		var rec := XDB.rec("Items", iid)
		var ce_id := 0
		for e in rec.get("effects", []):
			if int(e.get("code", 0)) == 44 and int(e.get("dataId", 0)) > 0:
				ce_id = int(e.get("dataId", 0))
				break
		var xinfo: Dictionary = xmap.get(ce_id, {})
		if xinfo.is_empty():
			bad_41.append([iid, "no_xinfo"])
			continue
		var fixed_aid := int(xinfo.get("fixed_actor", 0))
		var party := [fixed_aid, 8, 9, 10, 11] if fixed_aid > 0 else [8, 9, 10, 11, 1]
		var s := _state(true, party)
		var a: XActor = s.actor(fixed_aid) if fixed_aid > 0 else s.members()[0]
		# 先清掉角色身上可能自带的本心法三路技能，再补齐各路前置与可替换原招
		var all_learns: Array = xinfo.get("all_learns", [])
		for lsid in all_learns:
			a.skill_ids.erase(int(lsid))
		var routes: Dictionary = xinfo.get("routes", {})
		for ch in [0, 1, 2]:
			var rt: Dictionary = routes.get(ch, {})
			for psid in rt.get("prereqs", []):
				if not a.skill_ids.has(int(psid)):
					a.skill_ids.append(int(psid))
			for rsid in rt.get("replace_forgets", []):
				if not a.skill_ids.has(int(rsid)):
					a.skill_ids.append(int(rsid))
		a.skill_ids.sort()
		var init_skills: Array[int] = a.skill_ids.duplicate()
		# 交替验证 pass_common_id = true / false，确保无论是否传 common_id 通用规则都生效
		var pass_cid := (idx_i % 2) == 0
		for step_k in seq.size():
			var ch: int = seq[step_k]
			await _run_xinfa_ce(s, iid, ce_id, a, ch, pass_cid)
			var rt: Dictionary = routes[ch]
			var rep: Array = rt.get("replace_forgets", [])
			var alt: Array = rt.get("alt_learns", [])
			var lrn: Array = rt.get("learns", [])
			# 构造本步精确期望集合：init_skills - replace_forgets + 本路实际学招
			var want: Array[int] = []
			for sid in init_skills:
				if not rep.has(sid) and not want.has(sid):
					want.append(sid)
			for lsid in lrn:
				var lid := int(lsid)
				if alt.has(lid):
					# 1373 吕布邪练 var[14]==0 时学 4770，var[14]==1 时学 4767
					if (s.variable(14) == 1 and lid == 4767) or (s.variable(14) != 1 and lid == 4770):
						if not want.has(lid):
							want.append(lid)
				elif not want.has(lid):
					want.append(lid)
			want.sort()
			var got: Array[int] = a.skill_ids.duplicate()
			got.sort()
			if got != want:
				bad_41.append({"iid": iid, "ce": ce_id, "step": step_k, "ch": ch,
					"extra": got.filter(func(x): return not want.has(x)),
					"missing": want.filter(func(x): return not got.has(x))})
				break
	check("r2_all_41_xinfa_6step_exact", bad_41.is_empty(), bad_41.slice(0, 6))

	# (1b) 1373 吕布破限态（var[14]==1）切邪练学 4767、切走还回 3519+2766+2767 且清掉 4767
	var s_lb := _state(true, [6, 8, 9, 10, 11])
	s_lb.set_variable(14, 1)
	var lb := s_lb.actor(6)
	for sid in [3519, 2766, 2767]:
		if not lb.skill_ids.has(sid):
			lb.skill_ids.append(sid)
	await _run_xinfa_ce(s_lb, 1373, 1058, lb, 2)
	var ok_lb_e := lb.skill_ids.has(4740) and lb.skill_ids.has(4767) and not lb.skill_ids.has(4770) and not lb.skill_ids.has(3519) and not lb.skill_ids.has(2766) and not lb.skill_ids.has(2767)
	await _run_xinfa_ce(s_lb, 1373, 1058, lb, 1)
	var ok_lb_n := lb.skill_ids.has(4739) and not lb.skill_ids.has(4740) and not lb.skill_ids.has(4767) and lb.skill_ids.has(3519) and lb.skill_ids.has(2766) and lb.skill_ids.has(2767)
	check("r2_1373_lvbu_pxx_alt_and_restore", ok_lb_e and ok_lb_n, [ok_lb_e, ok_lb_n])

	# (1c) 真实背包入口（XItemScene）抽 5 件代表心法（1351/1370/1378/1384/1386）走完整 6 步，并测满格切路放行
	var bag_reps := [
		[1351, 0, []],
		[1370, 3, []],
		[1378, 10, [3644]],
		[1384, 39, []],
		[1386, 59, [2199]],
	]
	var bad_bag_6 := []
	for br in bag_reps:
		var biid: int = br[0]
		var baid: int = br[1]
		var pres: Array = br[2]
		var party := [baid, 8, 9, 10, 11] if baid > 0 else [8, 9, 10, 11, 1]
		var sb := _state(true, party)
		var ba: XActor = sb.actor(baid) if baid > 0 else sb.members()[0]
		for psid in pres:
			if not ba.skill_ids.has(int(psid)):
				ba.skill_ids.append(int(psid))
		for ch in seq:
			var r := await _real_use_item(sb, biid, 0, [ch])
			if not bool(r.consumed):
				bad_bag_6.append([biid, ch, "not_consumed"])
				break
		# 最终停在 ch=1（逆练），检查 1386 逆练=6902+6904 无 6901/6903/6905/2199；1378 逆练=4803+3644 无 4802/4804/4811
		if biid == 1386 and not (ba.skill_ids.has(6902) and ba.skill_ids.has(6904) and not ba.skill_ids.has(6901) and not ba.skill_ids.has(6903) and not ba.skill_ids.has(2199)):
			bad_bag_6.append([biid, "final_wrong"])
		if biid == 1378 and not (ba.skill_ids.has(4803) and ba.skill_ids.has(3644) and not ba.skill_ids.has(4802) and not ba.skill_ids.has(4804) and not ba.skill_ids.has(4811)):
			bad_bag_6.append([biid, "final_wrong"])
	check("r2_real_bag_5_xinfa_6step", bad_bag_6.is_empty(), bad_bag_6)

	# (2) 别处学的同号招不丢：通用 1351(4655)、固定硬忘 1375(4745)、三路共享 1392(7518)、附招 1381(824)
	var s_ext1 := _state(true, [8, 9, 10, 11, 1])
	var a_ext1: XActor = s_ext1.members()[0]
	a_ext1.learn_skill(4655)  # 别处学了同号 4655
	await _run_xinfa_ce(s_ext1, 1351, 1003, a_ext1, 0)
	var ext1_z := a_ext1.skill_ids.has(4654) and a_ext1.skill_ids.has(4655)
	await _run_xinfa_ce(s_ext1, 1351, 1003, a_ext1, 2)
	var ext1_e := a_ext1.skill_ids.has(4656) and a_ext1.skill_ids.has(4655) and not a_ext1.skill_ids.has(4654)
	await _run_xinfa_ce(s_ext1, 1351, 1003, a_ext1, 1)
	var ext1_n := a_ext1.skill_ids.has(4655) and not a_ext1.skill_ids.has(4656)
	await _run_xinfa_ce(s_ext1, 1351, 1003, a_ext1, 0)
	var ext1_z2 := a_ext1.skill_ids.has(4654) and a_ext1.skill_ids.has(4655)
	check("r2_ext_same_skill_kept_1351", ext1_z and ext1_e and ext1_n and ext1_z2, [ext1_z, ext1_e, ext1_n, ext1_z2])

	var s_ext2 := _state(true, [99, 8, 9, 10, 11])
	var a_ext2 := s_ext2.actor(99)
	a_ext2.skill_ids.erase(4744); a_ext2.skill_ids.erase(4745); a_ext2.skill_ids.erase(4746)
	a_ext2.learn_skill(4745)  # 别处学了 4745（原版 CE 1060 正/邪练硬忘 4745）
	await _run_xinfa_ce(s_ext2, 1375, 1060, a_ext2, 0)
	var ext2_z := a_ext2.skill_ids.has(4744) and a_ext2.skill_ids.has(4745)
	await _run_xinfa_ce(s_ext2, 1375, 1060, a_ext2, 2)
	var ext2_e := a_ext2.skill_ids.has(4746) and a_ext2.skill_ids.has(4745) and not a_ext2.skill_ids.has(4744)
	check("r2_ext_same_skill_kept_1375", ext2_z and ext2_e, [ext2_z, ext2_e])

	var s_ext3 := _state(true, [30, 8, 9, 10, 11])
	var a_ext3 := s_ext3.actor(30)
	a_ext3.skill_ids.append(3581); a_ext3.skill_ids.append(597)
	a_ext3.learn_skill(824)  # 别处学了 1381 邪练附招 824
	await _run_xinfa_ce(s_ext3, 1381, 1088, a_ext3, 2)
	await _run_xinfa_ce(s_ext3, 1381, 1088, a_ext3, 0)
	check("r2_ext_same_skill_kept_1381_824",
		a_ext3.skill_ids.has(824) and a_ext3.skill_ids.has(4901) and a_ext3.skill_ids.has(4920) and not a_ext3.skill_ids.has(4903))

	# 1392 三路共享招 7518 若先从别处学会，切路时绝不误删；且 7493/7499/7500 切走照常还回
	var s_ext4 := _state(true, [104, 8, 9, 10, 11])
	var a_ext4 := s_ext4.actor(104)
	for sid in [7493, 7499, 7500, 7518]:
		if not a_ext4.skill_ids.has(sid):
			a_ext4.skill_ids.append(sid)
	await _run_xinfa_ce(s_ext4, 1392, 1410, a_ext4, 0)
	await _run_xinfa_ce(s_ext4, 1392, 1410, a_ext4, 1)
	check("r2_ext_same_skill_kept_1392_7518",
		a_ext4.skill_ids.has(7518) and a_ext4.skill_ids.has(7516) and a_ext4.skill_ids.has(7493) and not a_ext4.skill_ids.has(7515) and not a_ext4.skill_ids.has(7499))

	# 满格时切换固定角色心法（1378 占满秘籍格后切逆练应放行且清旧）
	var s_full := _state(true, [10, 8, 9, 10, 11])
	var a_full := s_full.actor(10)
	await _real_use_item(s_full, 1378, 0, [0])  # 先练正练 4802
	var cap_full := XTianqiSecrets.limit(a_full, s_full)
	# 用其他通用心法被动填满剩余秘籍格
	for filler in [4654, 4657, 4660, 4663, 4666, 4669, 4672, 4675, 4678]:
		if XTianqiSecrets.used_slots(a_full, s_full) >= cap_full:
			break
		if not a_full.skill_ids.has(filler):
			a_full.skill_ids.append(filler)
	var at_cap := XTianqiSecrets.used_slots(a_full, s_full) == cap_full
	var r_full_sw := await _real_use_item(s_full, 1378, 0, [1])
	check("r2_full_slots_fixed_xinfa_switch_ok",
		at_cap and bool(r_full_sw.consumed) and a_full.skill_ids.has(4803) and not a_full.skill_ids.has(4802) and XTianqiSecrets.used_slots(a_full, s_full) == cap_full,
		[at_cap, r_full_sw.consumed, a_full.skill_ids.has(4803), a_full.skill_ids.has(4802), XTianqiSecrets.used_slots(a_full, s_full), cap_full])

	# (3) 存读档后再切也对（1386 逆练吃 2199 + 1378 邪练吃 3644 + 1364 邪练吃 3673 -> JSON 存读档 -> 切回正练全部清干净且还回原招）
	var s_sv := _state(true, [59, 10, 8, 9, 11])
	s_sv.actor(59).learn_skill(2199)
	s_sv.actor(10).learn_skill(3644)
	s_sv.actor(8).learn_skill(3673)
	await _run_xinfa_ce(s_sv, 1386, 1336, s_sv.actor(59), 1)  # 吃 2199，得 6902+6904
	await _run_xinfa_ce(s_sv, 1378, 1080, s_sv.actor(10), 2)  # 吃 3644，得 4804+4811
	await _run_xinfa_ce(s_sv, 1364, 1016, s_sv.actor(8), 2)   # 吃 3673，得 4693+4510
	var raw_json := JSON.stringify(s_sv.to_dict())
	var parsed: Dictionary = JSON.parse_string(raw_json)
	var s_ld := XState.from_dict(parsed)
	XState.current = s_ld
	XTianqiSave.after_load(s_ld)
	await _run_xinfa_ce(s_ld, 1386, 1336, s_ld.actor(59), 0)
	await _run_xinfa_ce(s_ld, 1378, 1080, s_ld.actor(10), 0)
	await _run_xinfa_ce(s_ld, 1364, 1016, s_ld.actor(8), 0)
	var ok_sv_59 := s_ld.actor(59).skill_ids.has(6901) and s_ld.actor(59).skill_ids.has(2199) and not s_ld.actor(59).skill_ids.has(6902) and not s_ld.actor(59).skill_ids.has(6904)
	var ok_sv_10 := s_ld.actor(10).skill_ids.has(4802) and s_ld.actor(10).skill_ids.has(3644) and not s_ld.actor(10).skill_ids.has(4804) and not s_ld.actor(10).skill_ids.has(4811)
	var ok_sv_8 := s_ld.actor(8).skill_ids.has(4691) and s_ld.actor(8).skill_ids.has(3673) and not s_ld.actor(8).skill_ids.has(4693) and not s_ld.actor(8).skill_ids.has(4510)
	check("r2_save_load_then_switch_ok", ok_sv_59 and ok_sv_10 and ok_sv_8, [ok_sv_59, ok_sv_10, ok_sv_8])

	# (4) 1386 正练门槛恢复：首次无 2199 照原版提示、不消耗；有 2199 只学 6901；练过任意一路后哪怕失去 2199 也算满足；且前置失败不破坏旧路
	var s_dy := _state(true, [59, 8, 9, 10, 11])
	var dy := s_dy.actor(59)
	dy.skill_ids.erase(2199)
	var r_fail := await _real_use_item(s_dy, 1386, 0, [0])
	var fail_toasted := (r_fail.toasts as Array).any(func(t): return str(t).contains("金乌矢*羿"))
	check("r2_1386_first_no_2199_toast_no_consume",
		not bool(r_fail.consumed) and fail_toasted and not dy.skill_ids.has(6901) and not dy.skill_ids.has(6904),
		[r_fail.consumed, r_fail.toasts, dy.skill_ids.has(6901)])
	dy.learn_skill(2199)
	var r_ok1 := await _real_use_item(s_dy, 1386, 0, [0])
	var ok_dy1 := bool(r_ok1.consumed) and dy.skill_ids.has(6901) and dy.skill_ids.has(2199) and not dy.skill_ids.has(6902) and not dy.skill_ids.has(6904)
	# 切逆练吃掉 2199，再切回正练应还回 2199 且只剩 6901
	await _real_use_item(s_dy, 1386, 0, [1])
	var ok_dy2 := dy.skill_ids.has(6902) and dy.skill_ids.has(6904) and not dy.skill_ids.has(2199) and not dy.skill_ids.has(6901)
	await _real_use_item(s_dy, 1386, 0, [0])
	var ok_dy3 := dy.skill_ids.has(6901) and dy.skill_ids.has(2199) and not dy.skill_ids.has(6902) and not dy.skill_ids.has(6904)
	# 已经练过任意一路后，若外因失去 2199 再选正练仍算满足
	dy.skill_ids.erase(2199)
	await _real_use_item(s_dy, 1386, 0, [0])
	var ok_dy4 := dy.skill_ids.has(6901) and not dy.skill_ids.has(2199) and not dy.skill_ids.has(6902) and not dy.skill_ids.has(6904)
	check("r2_1386_prereq_switch_and_practiced_ok", ok_dy1 and ok_dy2 and ok_dy3 and ok_dy4, [ok_dy1, ok_dy2, ok_dy3, ok_dy4])
	# 1386 卡面正练应显示前置「金乌矢*羿」且不带 6902/6904
	var txt1386 := _card_all_text(XSkinItemPage.card_data(XDB.rec("Items", 1386), false))
	check("r2_1386_card_shows_prereq_2199", txt1386.contains("金乌矢*羿"), txt1386.left(260))

	# 1390 晴明正练切逆练但缺 5434：前置失败时完整保留旧路正练，不清空
	var s_qm := _state(true, [33, 8, 9, 10, 11])
	var qm := s_qm.actor(33)
	qm.learn_skill(675); qm.learn_skill(676); qm.skill_ids.erase(5434)
	await _run_xinfa_ce(s_qm, 1390, 1342, qm, 0)
	await _run_xinfa_ce(s_qm, 1390, 1342, qm, 1)  # 缺 5434 应回滚保住正练
	check("r2_1390_failed_switch_preserves_old_route",
		qm.skill_ids.has(6918) and qm.skill_ids.has(6921) and qm.skill_ids.has(6922) and not qm.skill_ids.has(6919))

	# (5) 24 本 5★ 精通书满 5★ 后再用：提示已满、不消耗（真实背包入口 + CE 退书兜底）
	var s_m := _state(true, [8, 9, 10, 11, 1])
	var am: XActor = s_m.members()[0]
	var mastery_ids := []
	for iid in ids:
		var plan := XTianqiSkinShow.ce_book_plan(XDB.rec("Items", iid))
		if str(plan.get("kind", "")) == "mastery":
			mastery_ids.append([iid, int(plan.tiers[4])])
	var bad_m24 := []
	for pair in mastery_ids:
		var miid: int = pair[0]
		var max_sid: int = pair[1]
		am.skill_ids.append(max_sid)
		var reason := XTianqiSecrets.item_learn_reason(am, XDB.rec("Items", miid), s_m)
		var eff := XTianqiSecrets.item_effective(am, XDB.rec("Items", miid), s_m)
		if not reason.contains("已满 5★") or eff != 0:
			bad_m24.append([miid, max_sid, reason, eff])
		am.skill_ids.erase(max_sid)
	check("r2_all_24_mastery_5star_blocked", mastery_ids.size() == 24 and bad_m24.is_empty(), [mastery_ids.size(), bad_m24])
	# 1881 穿心枪术精通真实背包入口：吃 5 本升满 5★，第 6 本提示已满且不消耗，且选人行显示「已满 5★」
	var s_m6 := _state(true, [8, 9, 10, 11, 1])
	var am6: XActor = s_m6.members()[0]
	for _k in 5:
		await _real_use_item(s_m6, 1881, 0)
	var has_5218 := am6.skill_ids.has(5218)
	var r_6th := await _real_use_item(s_m6, 1881, 0)
	var row_m := {"right": "", "dim": true}
	XTianqiSkinShow.dress_target(XDB.rec("Items", 1881), am6, row_m)
	# CE 1167 直接运行兜底：满 5★ 退还 1 本不消耗
	s_m6.gain_item(1881, 1)
	var c_ce0 := s_m6.item_count(1881)
	s_m6.gain_item(1881, -1)
	s_m6.item_target_actor_id = am6.actor_id
	var h_m := CEHost.new()
	add_child(h_m)
	var im := MVInterpreter.new(h_m, 4, 0, XDB.rec("CommonEvents", 1167).list)
	im.common_id = 1167
	await im.run()
	var ce_refunded := s_m6.item_count(1881) == c_ce0
	h_m.queue_free()
	check("r2_1881_5star_real_use_no_consume_and_label",
		has_5218 and not bool(r_6th.consumed) and int(r_6th.ce_id) == 0 and str(row_m.right) == "已满 5★" and ce_refunded,
		[has_5218, r_6th.consumed, r_6th.ce_id, row_m.right, ce_refunded])

	# (6) 西游档零变动 + 开关 CE_BOOK_FIXES=false 完整退回
	var s_w := _state(false, [10, 8, 9, 11, 1])
	var mw := s_w.actor(10)
	mw.learn_skill(3644)
	await _run_xinfa_ce(s_w, 1378, 1080, mw, 0)
	await _run_xinfa_ce(s_w, 1378, 1080, mw, 1)
	var west_no_clean := mw.skill_ids.has(4802) and mw.skill_ids.has(4803) and not s_w.flags.has("tianqi")
	s_w.members()[1].skill_ids.append(5218)
	var west_mastery_free := XTianqiSecrets.item_learn_reason(s_w.members()[1], XDB.rec("Items", 1881), s_w) == ""
	check("r2_west_zero_change", west_no_clean and west_mastery_free, [west_no_clean, west_mastery_free])

	var s_off := _state(true, [10, 8, 9, 11, 1])
	XTianqiSecrets.CE_BOOK_FIXES = false
	var moff := s_off.actor(10)
	await _run_xinfa_ce(s_off, 1378, 1080, moff, 0)
	await _run_xinfa_ce(s_off, 1378, 1080, moff, 1)
	var off_no_clean := moff.skill_ids.has(4802) and moff.skill_ids.has(4803)
	s_off.members()[1].skill_ids.append(5218)
	var off_mastery_free := XTianqiSecrets.item_learn_reason(s_off.members()[1], XDB.rec("Items", 1881), s_off) == ""
	XTianqiSecrets.CE_BOOK_FIXES = true
	check("r2_switch_off_full_rollback", off_no_clean and off_mastery_free, [off_no_clean, off_mastery_free])

	# (7) P3-1 折行：_short_quote_mask 与逐字回扫 _in_short_quote 逐位 100% 一致，且长文线性完成
	_state(true)
	var samples := [
		"",
		"无引号普通文本",
		"「弯道超车I」／「遥遥领先I」",
		"「火球术」、「冰刺术」、「土锥术」、「风旋术」、「电球术」、「风旋术*秘」伤害 +12%",
		"『嵌套「短名」试』与《超长超过十四个字符的书名号不应该被锁住吧》",
		"「未闭合引号后面接正常字",
		"「遇，句读断开」与「短」",
		"「甲』乙」混用闭引号边界",
		"「恰好十四个字符长度测试啊」紧接「再一个」",
		"「超过十四个字符长度的测试啊哈」",
		"「「连续开」」与」」单独闭",
	]
	var bad_mask := []
	for seg in samples:
		var mask := XSkinText._short_quote_mask(seg)
		for i in range(seg.length()):
			var got_b := (not mask.is_empty()) and mask[i] != 0
			var ref_b := XSkinText._in_short_quote(seg, i)
			if got_b != ref_b:
				bad_mask.append([seg, i, got_b, ref_b])
				break
	# 6000 字长文线性压测
	var long_seg := "「火球术」、无引号测试段落，『冰刺术』；".repeat(300)
	var t0 := Time.get_ticks_usec()
	var lmask := XSkinText._short_quote_mask(long_seg)
	var dt_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	check("r2_p3_1_quote_mask_exact_and_linear",
		bad_mask.is_empty() and lmask.size() == long_seg.length() and dt_ms < 200.0,
		[bad_mask, lmask.size(), dt_ms])


## 不自动补书的真实背包入口（直接消耗背包现有库存，便于精准断言用前/用后书数与 XToast 提示）
func _bag_use_existing(s: XState, iid: int, actor_idx: int, choices: Array = []) -> Dictionary:
	var rec := XDB.rec("Items", iid)
	var scope := int(rec.get("scope", 0))
	var cnt_before := s.item_count(iid)
	XToast.shown.clear()
	s.clear_common_event()
	var page := XItemScene.new()
	add_child(page)
	await frames(3)
	var sel_ok := _select_item(page, iid)
	await frames(1)
	page.skin._on_card_button(0)
	await frames(1)
	if scope in [7, 8, 9, 10, 11]:
		page._actor = actor_idx
		page._use()
	var ce_id := s.peek_common_event()
	page.queue_free()
	await frames(2)
	var host_toasts := []
	if ce_id > 0:
		var ce := XDB.rec("CommonEvents", ce_id)
		var host := CEHost.new()
		host.answers = choices.duplicate()
		add_child(host)
		s.clear_common_event()
		var interp := MVInterpreter.new(host, 4, 0, ce.list)
		interp.common_id = ce_id
		await interp.run()
		host_toasts = host.toasts.duplicate()
		host.queue_free()
		await frames(1)
	return {
		"sel_ok": sel_ok, "ce_id": ce_id,
		"before": cnt_before, "after": s.item_count(iid),
		"toasts": host_toasts, "xtoasts": XToast.shown.duplicate(),
	}


func _xinfa_ledger(s: XState, actor_id: int, ce_id: int) -> Dictionary:
	return XTianqiSecrets._read_xinfa_entry(s, actor_id, ce_id)


## 2D. T956 返修 3（P1-2/P2-2/P2-3/P3-3/P3-4）：全部手写期望值断言（不依赖被测代码解析出的 routes），
## 逐条断言 书数、技能表、心法账 三样：1373 满 9/9 切大路、1390 缺前置、1386 各路、「我再想想」、77 共用事件、子事件直调、封印非空切路、坏数据容错与开关重建索引
func _test_r3_refund_and_edges() -> void:
	# (1) 1373 吕布满 9/9 切大路（手写期望值：逆练 4739 -> 满 9/9 切正练 4738+4768 差 1 格回滚、退书、写清差几格须先封印几本）
	var s1 := _state(true, [6, 8, 9, 10, 11])
	var lb := s1.actor(6)
	lb.skill_ids.erase(4738); lb.skill_ids.erase(4768); lb.skill_ids.erase(4739)
	lb.skill_ids.erase(4740); lb.skill_ids.erase(4767); lb.skill_ids.erase(4770)
	if not lb.skill_ids.has(3519):
		lb.skill_ids.append(3519)
	s1.gain_item(1373, 3)
	var r1_init := await _bag_use_existing(s1, 1373, 0, [1])  # 逆练 4739（占 1 格），书 3 -> 2
	var cap_lb := XTianqiSecrets.limit(lb, s1)
	var fillers := [4654, 4657, 4660, 4663, 4666, 4669, 4672, 4675, 4678, 4682]
	for fid in fillers:
		if XTianqiSecrets.used_slots(lb, s1) >= cap_lb:
			break
		if not lb.skill_ids.has(fid):
			lb.skill_ids.append(fid)
	var lb_used_full := XTianqiSecrets.used_slots(lb, s1)
	var lb_skills_before: Array[int] = lb.skill_ids.duplicate()
	lb_skills_before.sort()
	var r1_big := await _bag_use_existing(s1, 1373, 0, [0])  # 正练大路（需 2 格），应回滚并退回 1373
	var lb_skills_after: Array[int] = lb.skill_ids.duplicate()
	lb_skills_after.sort()
	var lb_led := _xinfa_ledger(s1, 6, 1058)
	var toast_ok: bool = (r1_big.xtoasts as Array).any(func(t):
		var st := str(t)
		return st.contains("秘籍上限 9") and st.contains("本路需 2 格") and st.contains("差 1 格") and st.contains("须先封印 1 本"))
	check("r3_1373_full_9_9_big_route_refund_toast_exact",
		cap_lb == 9 and lb_used_full == 9 and int(r1_init.after) == 2
		and int(r1_big.before) == 2 and int(r1_big.after) == 2
		and lb_skills_after == lb_skills_before
		and lb.skill_ids.has(4739) and lb.skill_ids.has(3519) and not lb.skill_ids.has(4738) and not lb.skill_ids.has(4768)
		and lb_led == {"route": 1, "granted": [4739], "removed": []}
		and toast_ok,
		{"cap": cap_lb, "used": lb_used_full, "init": r1_init.after, "big": [r1_big.before, r1_big.after],
			"led": lb_led, "xtoasts": r1_big.xtoasts})

	# (1b) 返修 4：1373 逆练、满 9/9 切邪练，二选一招被秘籍格拦下＝整次失败（退书、原路与原招都在、账不变、写清差 1 格）
	var s1b := _state(true, [6, 8, 9, 10, 11])
	var lx := s1b.actor(6)
	for sid in [4738, 4768, 4739, 4740, 4767, 4770]:
		lx.skill_ids.erase(sid)
	for sid in [3519, 2766, 2767]:
		if not lx.skill_ids.has(sid):
			lx.skill_ids.append(sid)
	s1b.gain_item(1373, 2)
	await _bag_use_existing(s1b, 1373, 0, [1])  # 逆练 4739，书 2 -> 1
	for fid in fillers:
		if XTianqiSecrets.used_slots(lx, s1b) >= 9:
			break
		if not lx.skill_ids.has(fid):
			lx.skill_ids.append(fid)
	var lx_used := XTianqiSecrets.used_slots(lx, s1b)
	var lx_before: Array[int] = lx.skill_ids.duplicate()
	lx_before.sort()
	var r1b := await _bag_use_existing(s1b, 1373, 0, [2])
	var lx_after: Array[int] = lx.skill_ids.duplicate()
	lx_after.sort()
	check("r4_1373_full_9_9_xie_alt_blocked_rolls_back",
		lx_used == 9 and int(r1b.before) == 1 and int(r1b.after) == 1
		and lx_after == lx_before
		and lx.skill_ids.has(4739) and lx.skill_ids.has(3519) and lx.skill_ids.has(2766) and lx.skill_ids.has(2767)
		and not lx.skill_ids.has(4740) and not lx.skill_ids.has(4767) and not lx.skill_ids.has(4770)
		and _xinfa_ledger(s1b, 6, 1058) == {"route": 1, "granted": [4739], "removed": []}
		and r1b.xtoasts == ["证道难度下吕布（弱者）秘籍上限 9（9 / 9，本路需 2 格，差 1 格），须先封印 1 本"],
		{"used": lx_used, "books": [r1b.before, r1b.after], "led": _xinfa_ledger(s1b, 6, 1058), "xtoasts": r1b.xtoasts})

	# (1c) 返修 4（P3-5）：sealed 里的脏值当没有，整个不是数组也不报错
	var s1c := _state(true, [6, 8, 9, 10, 11])
	s1c.gold = 999999
	var ld := s1c.actor(6)
	for sid in [4654, 4657]:
		if not ld.skill_ids.has(sid):
			ld.skill_ids.append(sid)
	var row_d := XTianqiSecrets._write_actor(s1c, 6)
	row_d["sealed"] = [null, "a", {}, [], "4657", true, 4654.0]
	var d_ids := XTianqiSecrets.sealed_ids(ld, s1c)
	var d_raw := XTianqiSecrets.sealed_raw(ld, s1c)
	var d_is := [XTianqiSecrets.is_sealed(ld, 4654, s1c), XTianqiSecrets.is_sealed(ld, 4657, s1c)]
	var d_seal := XTianqiSecrets.seal(s1c, ld, 4657)
	var d_after := XTianqiSecrets.sealed_ids(ld, s1c)
	row_d["sealed"] = "x"
	var e_ids := XTianqiSecrets.sealed_ids(ld, s1c)
	var e_seal := XTianqiSecrets.seal(s1c, ld, 4654)
	var e_after := XTianqiSecrets.sealed_ids(ld, s1c)
	var sec_f := {"actors": {"6": {"sealed": [null, {}, [], "4657", 4654.0]}}}
	XTianqiSecrets.fill(sec_f)
	check("r4_sealed_dirty_values_ignored",
		d_ids == [4654] and d_raw == [4654] and d_raw[0] is int and d_is == [true, false]
		and bool(d_seal.get("ok", false)) and d_after == [4654, 4657]
		and e_ids == [] and bool(e_seal.get("ok", false)) and e_after == [4654]
		and sec_f["actors"]["6"]["sealed"] == [4654],
		[d_ids, d_raw, d_is, d_seal, d_after, e_ids, e_seal, e_after, sec_f])

	# (2) 1390 晴明缺前置（手写期望值：首次缺 5434 退书＋空账；已有正练缺 5434 切逆练退书＋保住正练技能与心法账）
	var s2 := _state(true, [33, 8, 9, 10, 11])
	var qm := s2.actor(33)
	for sid in [6918, 6919, 6920, 6921, 6922, 5434]:
		qm.skill_ids.erase(sid)
	for sid in [675, 676]:
		if not qm.skill_ids.has(sid):
			qm.skill_ids.append(sid)
	s2.gain_item(1390, 2)
	var r2_first := await _bag_use_existing(s2, 1390, 0, [1])  # 缺 5434，首次逆练失败
	var ok2a: bool = int(r2_first.before) == 2 and int(r2_first.after) == 2 \
		and not qm.skill_ids.has(6919) and qm.skill_ids.has(675) and qm.skill_ids.has(676) \
		and _xinfa_ledger(s2, 33, 1342).is_empty()
	var r2_zheng := await _bag_use_existing(s2, 1390, 0, [0])  # 正练成功（消耗 1 本，2 -> 1）
	var qm_z_skills: Array[int] = qm.skill_ids.duplicate()
	qm_z_skills.sort()
	var r2_fail := await _bag_use_existing(s2, 1390, 0, [1])   # 再切逆练缺 5434，失败回滚退书（1 -> 1）
	var qm_after_skills: Array[int] = qm.skill_ids.duplicate()
	qm_after_skills.sort()
	var qm_led := _xinfa_ledger(s2, 33, 1342)
	check("r3_1390_missing_prereq_refund_skills_ledger_exact",
		ok2a and int(r2_zheng.after) == 1 and int(r2_fail.before) == 1 and int(r2_fail.after) == 1
		and qm_after_skills == qm_z_skills
		and qm.skill_ids.has(6918) and qm.skill_ids.has(6921) and qm.skill_ids.has(6922)
		and not qm.skill_ids.has(6919) and not qm.skill_ids.has(675) and not qm.skill_ids.has(676)
		and qm_led == {"route": 0, "granted": [6918, 6921, 6922], "removed": [675, 676]},
		{"ok2a": ok2a, "z": r2_zheng.after, "fail": [r2_fail.before, r2_fail.after], "led": qm_led})

	# (3) 1386 大羿各路（手写期望值：无 2199 正练只退 1 次不退两次；有 2199 走 正 -> 逆 -> 邪 -> 正，每步核书数、技能表、心法账）
	var s3 := _state(true, [59, 8, 9, 10, 11])
	var dy := s3.actor(59)
	for sid in [2199, 6901, 6902, 6903, 6904, 6905]:
		dy.skill_ids.erase(sid)
	s3.gain_item(1386, 5)
	var r3_no := await _bag_use_existing(s3, 1386, 0, [0])  # 原版 126 已退 1 本，绝不能退成 6 本！
	var ok3_no: bool = int(r3_no.before) == 5 and int(r3_no.after) == 5 \
		and not dy.skill_ids.has(6901) and not dy.skill_ids.has(6904) and _xinfa_ledger(s3, 59, 1336).is_empty()
	dy.skill_ids.append(2199)
	var r3_z1 := await _bag_use_existing(s3, 1386, 0, [0])
	var ok3_z1: bool = int(r3_z1.after) == 4 and dy.skill_ids.has(2199) and dy.skill_ids.has(6901) \
		and not dy.skill_ids.has(6902) and not dy.skill_ids.has(6904) \
		and _xinfa_ledger(s3, 59, 1336) == {"route": 0, "granted": [6901], "removed": []}
	var r3_n := await _bag_use_existing(s3, 1386, 0, [1])
	var ok3_n: bool = int(r3_n.after) == 3 and not dy.skill_ids.has(2199) and not dy.skill_ids.has(6901) \
		and dy.skill_ids.has(6902) and dy.skill_ids.has(6904) \
		and _xinfa_ledger(s3, 59, 1336) == {"route": 1, "granted": [6902, 6904], "removed": [2199]}
	var r3_e := await _bag_use_existing(s3, 1386, 0, [2])
	var ok3_e: bool = int(r3_e.after) == 2 and not dy.skill_ids.has(2199) and not dy.skill_ids.has(6902) and not dy.skill_ids.has(6904) \
		and dy.skill_ids.has(6903) and dy.skill_ids.has(6905) \
		and _xinfa_ledger(s3, 59, 1336) == {"route": 2, "granted": [6903, 6905], "removed": [2199]}
	var r3_z2 := await _bag_use_existing(s3, 1386, 0, [0])
	var ok3_z2: bool = int(r3_z2.after) == 1 and dy.skill_ids.has(2199) and dy.skill_ids.has(6901) \
		and not dy.skill_ids.has(6903) and not dy.skill_ids.has(6905) \
		and _xinfa_ledger(s3, 59, 1336) == {"route": 0, "granted": [6901], "removed": []}
	check("r3_1386_all_routes_book_skills_ledger_exact",
		ok3_no and ok3_z1 and ok3_n and ok3_e and ok3_z2,
		[ok3_no, ok3_z1, ok3_n, ok3_e, ok3_z2, s3.item_count(1386), _xinfa_ledger(s3, 59, 1336)])

	# (4) 「我再想想」（choice 3）：原版退 1 本，绝不退两次；技能表、心法账均不动
	var dy_before_cancel: Array[int] = dy.skill_ids.duplicate()
	dy_before_cancel.sort()
	var r4_cancel := await _bag_use_existing(s3, 1386, 0, [3])
	var dy_after_cancel: Array[int] = dy.skill_ids.duplicate()
	dy_after_cancel.sort()
	check("r3_cancel_choice_no_double_refund_exact",
		int(r4_cancel.before) == 1 and int(r4_cancel.after) == 1
		and dy_after_cancel == dy_before_cancel
		and _xinfa_ledger(s3, 59, 1336) == {"route": 0, "granted": [6901], "removed": []},
		[r4_cancel.before, r4_cancel.after, _xinfa_ledger(s3, 59, 1336)])

	# (5) 77 与 1381 共用 CE 1088：用 77 缺 597 切逆练回滚时退回实际使用的 77（绝不误退 1381）
	var s5 := _state(true, [30, 8, 9, 10, 11])
	var xl := s5.actor(30)
	for sid in [597, 4901, 4902, 4903, 4920, 4922, 824]:
		xl.skill_ids.erase(sid)
	s5.gain_item(77, 2)
	var r5_77 := await _bag_use_existing(s5, 77, 0, [1])
	check("r3_item77_shared_ce1088_refunds_77_not_1381",
		int(r5_77.before) == 2 and int(r5_77.after) == 2 and s5.item_count(1381) == 0
		and not xl.skill_ids.has(4902) and not xl.skill_ids.has(4922)
		and _xinfa_ledger(s5, 30, 1088).is_empty(),
		[r5_77.before, r5_77.after, s5.item_count(1381), _xinfa_ledger(s5, 30, 1088)])

	# (6) 子事件（指令 117）直接调用心法 CE、没吃书：回滚绝不凭空发书（即使之前用过书也不串台）
	XState.current = s2
	var qm_cnt_before := s2.item_count(1390)
	var qm_sk_before: Array[int] = qm.skill_ids.duplicate()
	qm_sk_before.sort()
	var sub_host1 := CEHost.new()
	sub_host1.answers = [1]  # 晴明缺 5434，子事件 117 调 CE 1342 失败回滚
	add_child(sub_host1)
	var parent_interp1 := MVInterpreter.new(sub_host1, 4, 12, [
		{"code": 117, "indent": 0, "parameters": [1342]},
		{"code": 0, "indent": 0, "parameters": []},
	])
	await parent_interp1.run()
	var sub1_ran: bool = sub_host1.toasts.any(func(t): return str(t).contains("尸鬼尽封"))
	sub_host1.queue_free()
	var qm_sk_after: Array[int] = qm.skill_ids.duplicate()
	qm_sk_after.sort()
	# 吕布满 9/9 切大路，通过子事件 117 调 CE 1058（背包 1373 先清到 0，断言真走过回滚且绝不变成 1）
	XState.current = s1
	XToast.shown.clear()
	s1.gain_item(1373, -s1.item_count(1373))
	var sub_host2 := CEHost.new()
	sub_host2.answers = [0]
	add_child(sub_host2)
	var parent_interp2 := MVInterpreter.new(sub_host2, 4, 15, [
		{"code": 117, "indent": 0, "parameters": [1058]},
		{"code": 0, "indent": 0, "parameters": []},
	])
	await parent_interp2.run()
	var sub2_ran: bool = XToast.shown.any(func(t): return str(t).contains("差 1 格"))
	sub_host2.queue_free()
	check("r3_subevent_117_never_refunds_books",
		sub1_ran and sub2_ran
		and s2.item_count(1390) == qm_cnt_before and qm_sk_after == qm_sk_before
		and _xinfa_ledger(s2, 33, 1342) == {"route": 0, "granted": [6918, 6921, 6922], "removed": [675, 676]}
		and s1.item_count(1373) == 0 and lb.skill_ids.has(4739) and not lb.skill_ids.has(4738)
		and _xinfa_ledger(s1, 6, 1058) == {"route": 1, "granted": [4739], "removed": []},
		[sub1_ran, sub2_ran, s2.item_count(1390), qm_cnt_before, s1.item_count(1373), _xinfa_ledger(s1, 6, 1058)])

	# (7) 封印非空时切路（无关已封完整保留；回滚完整还原；本书旧路若已封则切走清出 sealed）
	var s7 := _state(true, [6, 8, 9, 10, 11])
	s7.gold = 999999
	var lb7 := s7.actor(6)
	lb7.skill_ids.erase(4738); lb7.skill_ids.erase(4768); lb7.skill_ids.erase(4739)
	if not lb7.skill_ids.has(3519):
		lb7.skill_ids.append(3519)
	# 先加 2 本无关秘籍并封印，使 sealed 非空 = [4654, 4657]
	lb7.skill_ids.append(4654); lb7.skill_ids.append(4657)
	XTianqiSecrets.seal(s7, lb7, 4654)
	XTianqiSecrets.seal(s7, lb7, 4657)
	s7.gain_item(1373, 4)
	await _bag_use_existing(s7, 1373, 0, [1])  # 逆练 4739（书 4 -> 3）
	# 填满 9/9 后切正练大路失败，检查 sealed=[4654,4657] 不丢且书退回 3
	for fid in [4660, 4663, 4666, 4669, 4672, 4675, 4678, 4682]:
		if XTianqiSecrets.used_slots(lb7, s7) >= 9:
			break
		lb7.skill_ids.append(fid)
	var r7_rb := await _bag_use_existing(s7, 1373, 0, [0])
	var ok7a: bool = int(r7_rb.after) == 3 and XTianqiSecrets.sealed_ids(lb7, s7) == [4654, 4657] \
		and lb7.skill_ids.has(4739) and _xinfa_ledger(s7, 6, 1058) == {"route": 1, "granted": [4739], "removed": []}
	# 腾出 1 格（封印 4660 -> sealed=[4654,4657,4660]，生效格 8/9），切正练大路成功（书 3 -> 2）
	XTianqiSecrets.seal(s7, lb7, 4660)
	var r7_ok := await _bag_use_existing(s7, 1373, 0, [0])
	var ok7b: bool = int(r7_ok.after) == 2 and XTianqiSecrets.sealed_ids(lb7, s7) == [4654, 4657, 4660] \
		and lb7.skill_ids.has(4738) and lb7.skill_ids.has(4768) and not lb7.skill_ids.has(4739) and not lb7.skill_ids.has(3519) \
		and _xinfa_ledger(s7, 6, 1058) == {"route": 0, "granted": [4738, 4768], "removed": [3519]}
	# 把本书旧路 4738 也封印后，再切回逆练：4738 从 sealed 清除，无关已封 [4654,4657,4660] 完好保留（书 2 -> 1）
	XTianqiSecrets.seal(s7, lb7, 4738)
	var r7_back := await _bag_use_existing(s7, 1373, 0, [1])
	var ok7c: bool = int(r7_back.after) == 1 and XTianqiSecrets.sealed_ids(lb7, s7) == [4654, 4657, 4660] \
		and lb7.skill_ids.has(4739) and lb7.skill_ids.has(3519) and not lb7.skill_ids.has(4738) and not lb7.skill_ids.has(4768) \
		and _xinfa_ledger(s7, 6, 1058) == {"route": 1, "granted": [4739], "removed": []}
	check("r3_nonempty_sealed_switch_and_rollback", ok7a and ok7b and ok7c,
		[ok7a, ok7b, ok7c, XTianqiSecrets.sealed_ids(lb7, s7), _xinfa_ledger(s7, 6, 1058)])

	# (8) P2-3：坏 xinfa 类型容错（begin / commit / item_learn_reason 共用读取，坏的当没有，不崩不报错）
	var s8 := _state(true, [10, 8, 9, 11, 1])
	var a8 := s8.actor(10)
	var row8 := XTianqiSecrets._write_actor(s8, 10)
	row8["xinfa"] = "corrupted_string"
	var bad1 := XTianqiSecrets._read_xinfa_entry(s8, 10, 1080).is_empty()
	var _r8_1 := XTianqiSecrets.item_learn_reason(a8, XDB.rec("Items", 1378), s8)
	row8["xinfa"] = {"1080": {"route": "bad", "granted": "not_array", "removed": []}}
	var bad2 := XTianqiSecrets._read_xinfa_entry(s8, 10, 1080).is_empty()
	row8["xinfa"] = {"1080": {"route": "bad", "granted": [4802], "removed": []}}
	var bad_rt := XTianqiSecrets._read_xinfa_entry(s8, 10, 1080).is_empty()
	row8["xinfa"] = {"1080": {}}
	var bad_empty := XTianqiSecrets._read_xinfa_entry(s8, 10, 1080).is_empty()
	row8["xinfa"] = {"1080": {"route": 0, "granted": [null, "abc", 4802], "removed": [{}]}}
	var clean3 := XTianqiSecrets._read_xinfa_entry(s8, 10, 1080)
	row8["xinfa"] = 12345
	s8.gain_item(1378, 1)
	var r8_use := await _bag_use_existing(s8, 1378, 0, [0])  # 坏容器下正常切路并重建合法字典
	check("r3_p2_3_corrupt_xinfa_safe_read_write",
		bad1 and bad2 and bad_rt and bad_empty and clean3 == {"route": 0, "granted": [4802], "removed": []}
		and int(r8_use.after) == 0 and a8.skill_ids.has(4802)
		and _xinfa_ledger(s8, 10, 1080) == {"route": 0, "granted": [4802], "removed": []},
		[bad1, bad2, bad_rt, bad_empty, clean3, _xinfa_ledger(s8, 10, 1080)])

	# (9) P3-3：CE_BOOK_FIXES 开关切换后 _ensure_index 自动重建（1881 含/不含 5204、1378 含/不含 4804 在 true/false 间准确切换）
	_state(true)
	XTianqiSecrets.CE_BOOK_FIXES = true
	XTianqiSecrets._ensure_index()
	var s1881_on: Array = XTianqiSecrets._ce_item_info[1881].skills.duplicate()
	var s1378_on: Array = XTianqiSecrets._ce_item_info[1378].skills.duplicate()
	XTianqiSecrets.CE_BOOK_FIXES = false
	XTianqiSecrets._ensure_index()
	var s1881_off: Array = XTianqiSecrets._ce_item_info[1881].skills.duplicate()
	var s1378_off: Array = XTianqiSecrets._ce_item_info[1378].skills.duplicate()
	XTianqiSecrets.CE_BOOK_FIXES = true
	XTianqiSecrets._ensure_index()
	var s1881_back: Array = XTianqiSecrets._ce_item_info[1881].skills.duplicate()
	var s1378_back: Array = XTianqiSecrets._ce_item_info[1378].skills.duplicate()
	check("r3_p3_3_ce_book_fixes_rebuilds_index",
		s1881_on.has(5214) and not s1881_on.has(5204) and s1378_on.has(4804)
		and s1881_off.has(5204) and not s1378_off.has(4804)
		and s1881_back.has(5214) and not s1881_back.has(5204) and s1378_back.has(4804),
		[s1881_on, s1881_off, s1881_back, s1378_on, s1378_off, s1378_back])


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
	await _test_r2_xinfa_and_mastery()
	await _test_r3_refund_and_edges()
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
