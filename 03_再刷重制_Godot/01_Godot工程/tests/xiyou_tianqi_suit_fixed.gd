extends Node
## 【小A·T672】天启篇原版单件套装拆归固定词条／装备固有特效专项（养成线二期 2E）：
## 一、数据表 suit_single_fixed.json 全量核对：49 套有成员纯单件套＋42 套空单件套，与 suit_template 零重叠，混合套 101／143 不入表。
## 二、全库 49 套有成员纯单件套逐套对照（ENABLED=false 拆前 vs ENABLED=true 拆后）：
##     技能列表、状态列表、八项能力、十项 xparam、十项 sparam、掉率总额、金钱总额、reward 全部精确相等，且拆后脱离 XEquipSuits 归 XTianqiSuitFixed。
## 三、总账归属（XTianqiLedger）：单件套状态（#8 缝合 38、#194 魔星 630、#113 人马必胜 648、#67 黑暗 5、#135 重伤 699/鱼咒 700 等）
##     与单件套技能（#3 幸运7 277 等）从 suit/actor 拆归 equip（固定词条桶）；#8 缝合实打伤害与终伤 +5% 拆前拆后完全一致；
##     nine_off_skill／nine_off_suit_skill 继续管束；自定义 paramRate 归 equip 10% 顶。
## 四、同套多件去重（#106 狄佳恩 2665＋4100）、混合单＋多件装备（A3985 黄金律法之鞋 suits=[183,172]）、
##     与 2A 名额／2B 模板解耦、混合套 101／143 保留在 XEquipSuits、XGearInfo 展示、回退开关 ENABLED=false、西游档零改动。

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _ids() -> Array:
	return XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))


func _logic(tianqi := true) -> XBattleLogic:
	var w := _ids()
	var lineup := [w[0], w[1], w[2], w[3], w[4]]
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", lineup)
		XTianqi.take_pending()
	else:
		s = XState.new()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	for id in lineup:
		s.actor(id).recover_all()
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	return lg


func _equip_records(a: XActor, recs: Array) -> void:
	a.keep_unequippable = true
	for i in range(a.equips.size()):
		a.equips[i] = {}
	for i in range(recs.size()):
		var item: Dictionary = (recs[i] as Dictionary).duplicate(true)
		if i + 1 < a.equips.size():
			a.equips[i + 1] = item
		else:
			a.equips.append(item)
	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()


func _db_gear(kind: String, id: int) -> Dictionary:
	var rec := XDB.rec("Weapons" if kind == "weapon" else "Armors", id).duplicate(true)
	rec["kind"] = kind
	return rec


func _snapshot(a: XActor, s: XState) -> Dictionary:
	var sk := a.native_skill_ids().duplicate()
	sk.sort()
	var st := []
	for x in a.states():
		st.append(int(x.get("id", 0)))
	st.sort()
	var pr := []
	for i in range(8):
		pr.append(a.param(i))
	var xp := []
	for i in range(10):
		xp.append(snappedf(a.xparam(i), 0.00001))
	var sp := []
	for i in range(10):
		sp.append(snappedf(a.sparam(i), 0.00001))
	return {
		"skills": sk,
		"states": st,
		"params": pr,
		"xparams": xp,
		"sparams": sp,
		"drop_bonus": snappedf(XTianqiDrop.party_bonus(s, [a]), 0.0001),
		"drop_mult": snappedf(XTianqiDrop.party_mult(s, [a]), 0.0001),
		"money_bonus": snappedf(XTianqiMoney.income_bonus([a], s), 0.0001),
		"reward_gold": snappedf(XEquipSuits.reward([a], 100.0, 1), 0.0001),
		"reward_drop": snappedf(XEquipSuits.reward([a], 1.0, 2), 0.0001),
	}


func _skill(element := 1, dmg_type := 1, id := 99992) -> Dictionary:
	return {"id": id, "scope": 1, "hitType": 2, "damage": {"type": dmg_type, "elementId": element, "critical": false, "variance": 0, "formula": "10000"},
		"effects": [], "stypeId": 1, "mpCost": 0, "tpCost": 0, "note": ""}


func _run() -> void:
	XMessageBox.auto = true
	seed(20261205)
	XTianqiSuits.ENABLED = true
	XTianqiSuits.TEMPLATE = true
	XTianqiSuits.ATTACK_STANDALONE = true
	XTianqiSuits.PER_TIER = true
	XTianqiSuitFixed.ENABLED = true
	XTianqiSuitFixed.reload_table()

	# 一、表加载与分类边界
	var tbl := XTianqiSuitFixed.table()
	var suits_map: Dictionary = tbl.get("suits", {})
	var empty_ids: Array = tbl.get("empty_single_ids", [])
	_check("table_loaded_49_plus_42", suits_map.size() == 49 and empty_ids.size() == 42, [suits_map.size(), empty_ids.size()])
	var tpl_suits: Dictionary = XTianqiSuits.template_table().get("suits", {})
	var overlap := []
	for sid in suits_map:
		if tpl_suits.has(sid):
			overlap.append(sid)
	_check("no_overlap_with_template", overlap.is_empty(), overlap)
	_check("mixed_not_single", not XTianqiSuitFixed.is_single_suit(101) and not XTianqiSuitFixed.is_single_suit(143))

	var lg := _logic(true)
	var s := lg.state
	var a: XActor = s.actor(_ids()[0])
	var enemy: XEnemy = lg.enemies[0]

	# 二、全库 49 套有成员纯单件套逐套核拆前（ENABLED=false）vs 拆后（ENABLED=true）总额精确相等
	var sids := []
	for k in suits_map:
		sids.append(int(k))
	sids.sort()
	var mismatch := []
	var strip_fail := []
	var open_cnt := 0
	var closed_cnt := 0
	for sid in sids:
		var entry: Dictionary = suits_map[str(sid)]
		if bool(entry.get("open", false)):
			open_cnt += 1
		else:
			closed_cnt += 1
		var m0: Dictionary = entry.members[0]
		var rec := _db_gear(str(m0.kind), int(m0.id))
		# 拆前：ENABLED=false
		XTianqiSuitFixed.ENABLED = false
		_equip_records(a, [rec])
		var before := _snapshot(a, s)
		# 拆后：ENABLED=true
		XTianqiSuitFixed.ENABLED = true
		_equip_records(a, [rec])
		var after := _snapshot(a, s)
		if before != after:
			mismatch.append({"suit": sid, "before": before, "after": after})
		# 剥离验证：不在 XEquipSuits.active，而在 XTianqiSuitFixed.active_suits
		var defs: Array = XDB.table("EquipSuits")
		var orig_bs: Array = defs[sid].bonuses
		var in_suit := XEquipSuits.active(a).any(func(b): return orig_bs.any(func(ob): return is_same(b, ob)))
		var in_fixed := XTianqiSuitFixed.active_suits(a).has(sid)
		if in_suit or not in_fixed:
			strip_fail.append({"suit": sid, "in_suit": in_suit, "in_fixed": in_fixed})
	_check("all_49_open_closed_split", open_cnt == 40 and closed_cnt == 9, [open_cnt, closed_cnt])
	_check("all_49_before_eq_after", mismatch.is_empty(), mismatch.slice(0, 3))
	_check("all_49_stripped_to_fixed", strip_fail.is_empty(), strip_fail.slice(0, 3))

	# 表外 0 成员单件套（42 套之一，如 43 赌徒 +20% 掉率）兜底拆出且总额相等
	var empty_sid := int(empty_ids[0])
	var synth := {"kind": "armor", "name": "空单件测试", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3, "equipment": {"suits": [empty_sid]}}
	XTianqiSuitFixed.ENABLED = false
	_equip_records(a, [synth])
	var e_before := _snapshot(a, s)
	XTianqiSuitFixed.ENABLED = true
	_equip_records(a, [synth])
	var e_after := _snapshot(a, s)
	_check("empty_single_fallback_equal", e_before == e_after and XTianqiSuitFixed.active_suits(a) == [empty_sid] and XEquipSuits.active(a).is_empty(), [e_before, e_after])

	# 三、总账归属（拆归固定词条 equip 桶）与实打伤害相等
	# 3a. #8 缝合小刀（A487，State 38 缝合，T200 归池 ③终伤 +5%）
	var knife := _db_gear("armor", 487)
	var st38 := XDB.rec("States", 38)
	var sk_hit := _skill(1, 1, 99992)
	XTianqiSuitFixed.ENABLED = false
	_equip_records(a, [knife])
	var bkt_knife_before := XTianqiLedger.bucket_of(st38, a)
	var dmg_knife_before := XDamage.calculate(sk_hit, a, enemy, {"critical": false, "variance": false, "rawValue": 10000.0})
	XTianqiSuitFixed.ENABLED = true
	_equip_records(a, [knife])
	var bkt_knife_after := XTianqiLedger.bucket_of(st38, a)
	var dmg_knife_after := XDamage.calculate(sk_hit, a, enemy, {"critical": false, "variance": false, "rawValue": 10000.0})
	_check("knife8_bucket_suit_to_equip", bkt_knife_before == "suit" and bkt_knife_after == "equip", [bkt_knife_before, bkt_knife_after])
	_check("knife8_damage_exact_equal", int(dmg_knife_before.value) == int(dmg_knife_after.value) and int(dmg_knife_after.value) > 0, [dmg_knife_before.value, dmg_knife_after.value])
	_check("knife8_ledger_zero_violations", XTianqiLedger.violations.is_empty(), XTianqiLedger.violations)

	# 3b. 其余代表状态套（#194 魔星 St630、#113 割魂刀 St648、#67 眼罩 St5、#135 黄金腰包 St699/700）全归 equip 桶
	var st_bucket_bad := []
	for pair in [[4094, "armor", 630], [1071, "weapon", 648], [1611, "armor", 5], [2543, "armor", 699], [2543, "armor", 700]]:
		var g := _db_gear(str(pair[1]), int(pair[0]))
		var st_obj := XDB.rec("States", int(pair[2]))
		XTianqiSuitFixed.ENABLED = false
		_equip_records(a, [g])
		var bb := XTianqiLedger.bucket_of(st_obj, a)
		XTianqiSuitFixed.ENABLED = true
		_equip_records(a, [g])
		var ba := XTianqiLedger.bucket_of(st_obj, a)
		if bb != "suit" or ba != "equip":
			st_bucket_bad.append([pair, bb, ba])
	_check("combat_states_bucket_equip", st_bucket_bad.is_empty(), st_bucket_bad)

	# 3c. 技能单件套（#3 幸运7 Skill 277）：归 equip 桶；掉率来源名改为「固有特效」且总值不变；
	# 未进 skill_rework 的单件套技能继续受 nine_off_skill／nine_off_suit_skill 管束
	var luck7 := _db_gear("armor", 240)
	var sk277 := XDB.rec("Skills", 277)
	XTianqiSuitFixed.ENABLED = true
	_equip_records(a, [luck7])
	var luck_srcs := XTianqiDrop.sources_of(a)
	var has_fixed_drop := luck_srcs.any(func(x): return str(x.name) == XTianqiSuitFixed.LABEL_DROP_SRC and is_equal_approx(float(x.value), 5.0))
	var has_suit_drop := luck_srcs.any(func(x): return str(x.name) == "套装")
	_check("luck7_skill_bucket_equip", XTianqiLedger.bucket_of(sk277, a) == "equip", XTianqiLedger.bucket_of(sk277, a))
	_check("luck7_drop_source_label_fixed", has_fixed_drop and not has_suit_drop, luck_srcs)
	var raw_sk := {"id": 999988, "stypeId": 4, "name": "测试单件技能"}
	var sk_tbl := tbl.duplicate(true)
	sk_tbl.suits["8"] = sk_tbl.suits["8"].duplicate(true)
	sk_tbl.suits["8"].effects = {"skills": [999988]}
	XTianqiSuitFixed.reload_table(sk_tbl)
	_equip_records(a, [knife])
	_check("fixed_skill_nine_off_guarded",
		XTianqiLedger.bucket_of(raw_sk, a) == "equip" and XTianqiLedger.nine_off_skill(a, raw_sk) and XTianqiLedger.nine_off_suit_skill(a, raw_sk),
		[XTianqiLedger.bucket_of(raw_sk, a), XTianqiLedger.nine_off_skill(a, raw_sk), XTianqiLedger.nine_off_suit_skill(a, raw_sk)])
	XTianqiSuitFixed.reload_table()

	# 3d. 自定义 paramRate 单件套：归 equip 10% 封顶（而非 suit 旧九线 30%），加算同特性 21 口径（+25% 压到 +10%）
	var custom_tbl := tbl.duplicate(true)
	custom_tbl.suits["8"] = custom_tbl.suits["8"].duplicate(true)
	custom_tbl.suits["8"].effects = {"param_rate": [1.0, 1.0, 1.25, 1.0, 1.0, 1.0, 1.0, 1.0]}
	XTianqiSuitFixed.reload_table(custom_tbl)
	_equip_records(a, [knife])
	var pr_atk := a.param_rate(2)
	var base_no_gear: float
	_equip_records(a, [])
	base_no_gear = a.param_rate(2)
	_check("custom_param_rate_capped_at_equip_10pct", is_equal_approx(pr_atk - base_no_gear, 0.10), [pr_atk, base_no_gear, pr_atk - base_no_gear])
	XTianqiSuitFixed.reload_table()

	# 四、多件共套与边界场景
	# 4a. #106 狄佳恩（A2665 副手＋A4100 护手同穿）：去重 1 个 State 250，归 equip 桶
	_equip_records(a, [_db_gear("armor", 2665), _db_gear("armor", 4100)])
	var cnt250 := a.states().filter(func(st): return int(st.get("id", 0)) == 250).size()
	_check("same_single_suit_two_pieces_dedup", cnt250 == 1 and XTianqiSuitFixed.active_suits(a) == [106] and XTianqiLedger.bucket_of(XDB.rec("States", 250), a) == "equip", cnt250)

	# 4b. A3985 黄金律法之鞋（suits=[183, 172]）：172 拆归固词，183 多件套仍留在 XEquipSuits
	var law_shoe := _db_gear("armor", 3985)
	var law_p2 := {"kind": "armor", "name": "律法2", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3, "meta": {"req_level": "70"}, "equipment": {"suits": [183]}}
	var law_p3 := {"kind": "armor", "name": "律法3", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 4, "meta": {"req_level": "70"}, "equipment": {"suits": [183]}}
	_equip_records(a, [law_shoe, law_p2, law_p3])
	var has_183_tpl := XEquipSuits.active(a).any(func(b): return b.has("tqTemplate") and int(b.tqTemplate.get("suit", 0)) == 183)
	_check("mixed_gear_183_and_172", has_183_tpl and XTianqiSuitFixed.active_suits(a) == [172], [has_183_tpl, XTianqiSuitFixed.active_suits(a)])

	# 4c. 2A 关闭时 2E 仍独立工作（与 2A 解耦）
	XTianqiSuits.ENABLED = false
	_equip_records(a, [knife])
	_check("decoupled_from_2a", XEquipSuits.active(a).is_empty() and XTianqiSuitFixed.active_suits(a) == [8] and XTianqiLedger.bucket_of(st38, a) == "equip")
	XTianqiSuits.ENABLED = true

	# 4d. 混合套 101 哥布林脚趾（1/3 件）留在 XEquipSuits，不被 2E 误拆
	var gob := _db_gear("armor", 2579)
	_equip_records(a, [gob])
	_check("mixed_101_stays_in_equip_suits", not XEquipSuits.active(a).is_empty() and XTianqiSuitFixed.active_suits(a).is_empty())

	# 4e. XGearInfo 旧详情页在天启篇展示「固有特效：」，关开关回原样
	var box := VBoxContainer.new()
	add_child(box)
	XGearInfo.details(box, knife, a)
	var labels_on := []
	for ch in box.get_children():
		if ch is Label:
			labels_on.append((ch as Label).text)
	for ch in box.get_children():
		ch.queue_free()
	XTianqiSuitFixed.ENABLED = false
	XGearInfo.details(box, knife, a)
	var labels_off := []
	for ch in box.get_children():
		if ch is Label:
			labels_off.append((ch as Label).text)
	XTianqiSuitFixed.ENABLED = true
	box.queue_free()
	_check("gear_info_fixed_header",
		labels_on.any(func(t): return str(t) == "固有特效：缝合小刀") and not labels_on.any(func(t): return str(t).contains("已装备")),
		labels_on)
	_check("gear_info_off_original", labels_off.any(func(t): return str(t).contains("已装备")), labels_off)
	# 返修 R1（P3-1）：黄金腰包、凯旋之歌标题改实名；49 套标题逐套扫，不再有 xx、单独的新／旧这类占位
	var title_bad := []
	var placeholder := RegEx.create_from_string("[xX]{2}|(^|\\s)[新旧](\\s|$)")
	for k in suits_map:
		var m0t: Dictionary = suits_map[k].members[0]
		var gbox := VBoxContainer.new()
		add_child(gbox)
		XGearInfo.details(gbox, _db_gear(str(m0t.kind), int(m0t.id)), a)
		var heads := []
		for ch in gbox.get_children():
			if ch is Label and (ch as Label).text.begins_with(XTianqiSuitFixed.LABEL_HEADER):
				heads.append((ch as Label).text)
		gbox.free()
		var want := XTianqiSuitFixed.LABEL_HEADER + str(suits_map[k].get("display_name", suits_map[k].name))
		if not heads.has(want) or heads.any(func(t): return placeholder.search(str(t).trim_prefix(XTianqiSuitFixed.LABEL_HEADER)) != null):
			title_bad.append([k, heads])
	var head_of := func(kind: String, gid: int) -> Array:
		var hb := VBoxContainer.new()
		add_child(hb)
		XGearInfo.details(hb, _db_gear(kind, gid), a)
		var hs := []
		for ch in hb.get_children():
			if ch is Label and (ch as Label).text.begins_with(XTianqiSuitFixed.LABEL_HEADER):
				hs.append((ch as Label).text)
		hb.free()
		return hs
	var belt_heads: Array = head_of.call("armor", 2543)
	var song_m: Dictionary = suits_map["32"].members[0]
	var song_heads: Array = head_of.call(str(song_m.kind), int(song_m.id))
	_check("gear_info_titles_no_placeholder",
		title_bad.is_empty() and belt_heads == ["固有特效：重伤与鱼咒"] and song_heads == ["固有特效：凯旋"],
		[title_bad.slice(0, 5), belt_heads, song_heads])

	# 4f. 返修 R1（P2-1）：混穿单件套＋多件套时，拆出的状态按拆前位置插回，同优先级先后不变。
	# 吕布穿缝合小刀＋红魔重盔／重甲／重靴，刷新状态表后友方目标确认阶段输入 1～149 拆前拆后逐个相等（修前伤害 2：40 对 30），
	# 另两组混穿同样对照；状态表（不排序）与 states／statesResist／skills 合并次序也逐项相等。
	if s.actor(6) == null:
		XTianqi._joining = true
		s.add_actor(6)
		XTianqi._joining = false
	var lv: XActor = s.actor(6)
	var ally: XActor = s.actor(_ids()[1])
	var law_p2b := law_p2.duplicate(true)
	var law_p3b := law_p3.duplicate(true)
	var mix_cfgs := {
		"lvbu_knife_hongmo": [knife, _db_gear("armor", 4184), _db_gear("armor", 4185), _db_gear("armor", 4186)],
		"blade_belt_hongmo_mech": [_db_gear("weapon", 1071), _db_gear("armor", 2543), _db_gear("armor", 4438), _db_gear("armor", 4439), _db_gear("armor", 4440)],
		"eyepatch_mostar_law": [_db_gear("armor", 1611), _db_gear("armor", 4094), law_shoe, law_p2b, law_p3b],
	}
	var mix_bad := {}
	for cfg in mix_cfgs:
		var recs: Array = mix_cfgs[cfg]
		var runs := []
		for en in [false, true]:
			XTianqiSuitFixed.ENABLED = en
			_equip_records(lv, recs)
			var order := []
			for x in lv.states():
				order.append(int(x.get("id", 0)))
			var merged := {}
			for key in ["states", "statesResist", "skills"]:
				merged[key] = XTianqiSuitFixed.merge_ids(lv, key, XEquipSuits.ids(lv, key))
			var outs := []
			for v in range(1, 150):
				outs.append(XDamage.apply_state_effects(float(v), _skill(), lv, ally, [], "confirm"))
			runs.append({"order": order, "merged": merged, "outs": outs})
		var diffs := []
		for i in range(149):
			if runs[0].outs[i] != runs[1].outs[i]:
				diffs.append([i + 1, runs[0].outs[i], runs[1].outs[i]])
		if runs[0].order != runs[1].order or runs[0].merged != runs[1].merged or not diffs.is_empty():
			mix_bad[cfg] = {"order": [runs[0].order, runs[1].order], "merged_eq": runs[0].merged == runs[1].merged, "diff_n": diffs.size(), "diff": diffs.slice(0, 3)}
	XTianqiSuitFixed.ENABLED = true
	_check("mixed_wear_confirm_order_equal", mix_bad.is_empty(), mix_bad)

	# 五、西游档零改动（XTianqi.active == false）
	var lg_xy := _logic(false)
	var s_xy := lg_xy.state
	var b_xy: XActor = s_xy.actor(_ids()[0])
	_check("xiyou_inactive", not XTianqi.active(s_xy) and not XTianqiSuitFixed.on(b_xy))
	var xy_bad := []
	for sid in [3, 7, 8, 47, 106, 168, 194, 215, 216, 219]:
		var m0: Dictionary = suits_map[str(sid)].members[0]
		var rec := _db_gear(str(m0.kind), int(m0.id))
		XTianqiSuitFixed.ENABLED = false
		_equip_records(b_xy, [rec])
		var x0 := _snapshot(b_xy, s_xy)
		var x0_act := XEquipSuits.active(b_xy).size()
		XTianqiSuitFixed.ENABLED = true
		_equip_records(b_xy, [rec])
		var x1 := _snapshot(b_xy, s_xy)
		var x1_act := XEquipSuits.active(b_xy).size()
		if x0 != x1 or x0_act != x1_act or x1_act == 0 or not XTianqiSuitFixed.active(b_xy).is_empty():
			xy_bad.append([sid, x0_act, x1_act])
	_check("xiyou_zero_change", xy_bad.is_empty(), xy_bad)

	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
