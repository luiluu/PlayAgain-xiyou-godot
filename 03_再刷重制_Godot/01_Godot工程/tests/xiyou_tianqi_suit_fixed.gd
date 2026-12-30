extends Node
## 【小A·T672／T717】天启篇原版单件套装拆归固定词条／装备固有特效专项（养成线二期 2E＋D308 压线去重）：
## 一、数据表 suit_single_fixed.json 全量核对：49 套有成员纯单件套＋42 套空单件套，与 suit_template 零重叠，混合套 101／143 不入表。
## 二、全库 49 套有成员纯单件套逐套核对：
##     - 14 套 combat＋1 套 empty（15 套；T721 D316 起 #135 转 drop_money）：拆前（ENABLED=false）vs 拆后（ENABLED=true）全部精确相等；
##     - 34 套 drop_money（含 #135 黄金腰包，T721 D316）：按 D308 压线至单件 drop_plus+money_plus≤10（两样都有各 5，单掉率 #3=7 其余=10，单金钱 #13=10），表内直出不落档；
##     - 4 套双计（#3/#215/#216/#219）：去掉技能 277/281/351/4818，XTianqiDrop.sources_of 与 XTianqiMoney.income_bonus 不再重复算。
## 三、总账归属（XTianqiLedger）：单件套状态（#8 缝合 38、#194 魔星 630、#113 人马必胜 648、#67 黑暗 5、#135 重伤 699/鱼咒 700 等）
##     与单件套技能（#24 饮魔 586 等）从 suit/actor 拆归 equip（固定词条桶）；#8 缝合实打伤害与终伤 +5% 拆前拆后完全一致；
##     nine_off_skill／nine_off_suit_skill 继续管束；自定义 paramRate 归 equip 10% 顶。
## 四、同套多件去重（#106 狄佳恩 2665＋4100）、混合单＋多件装备（A3985 黄金律法之鞋 suits=[183,172]）、
##     与 2A 名额／2B 模板解耦、混合套 101／143 保留在 XEquipSuits、XGearInfo 展示（含 T717 五套改名＋#172 空标题省略＋压线数值一致）、
##     回退开关 ENABLED=false、西游档零改动。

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
	XTianqiFukong.test_free_route = true  # T920 选路锁死后，测试反复切路线的口子
	XTianqiGear.ARMOR_FINAL = false  # 合批 qifeng-1222a：T838（D468）起防具固定元素伤默认按终态 1%～3%；本专项核备注文字与原数值，照原口径跑（终态另在 shoe_det_fin 验）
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

	# 二、全库 49 套有成员纯单件套逐套核对：
	#   - combat（14 套）＋empty（1 套）：拆前（ENABLED=false）vs 拆后（ENABLED=true）精确相等
	#   - drop_money（34 套）：按 D308 压线 ≤10%（两样都有各 5），表内直出不落档
	_equip_records(a, [])
	var bare_drop := XTianqiDrop.party_bonus(s, [a])
	var bare_money := XTianqiMoney.income_bonus([a], s)
	var sids := []
	for k in suits_map:
		sids.append(int(k))
	sids.sort()
	var combat_mismatch := []
	var cap_mismatch := []
	var strip_fail := []
	var open_cnt := 0
	var closed_cnt := 0
	var dm_cnt := 0
	var ce_cnt := 0
	for sid in sids:
		var entry: Dictionary = suits_map[str(sid)]
		var cat := str(entry.get("category", ""))
		if bool(entry.get("open", false)):
			open_cnt += 1
		else:
			closed_cnt += 1
		var m0: Dictionary = entry.members[0]
		var rec := _db_gear(str(m0.kind), int(m0.id))
		if cat == "drop_money":
			dm_cnt += 1
			XTianqiSuitFixed.ENABLED = true
			_equip_records(a, [rec])
			var eff: Dictionary = entry.get("effects", {})
			var want_d := float(eff.get("drop_plus", 0))
			var want_m := float(eff.get("money_plus", 0))
			var got_d := snappedf(XTianqiDrop.party_bonus(s, [a]) - bare_drop, 0.0001)
			var got_m := snappedf(XTianqiMoney.income_bonus([a], s) - bare_money, 0.0001)
			var rw_d := snappedf(XEquipSuits.reward([a], 1.0, 2) - 1.0, 0.0001)
			var rw_m := snappedf(XEquipSuits.reward([a], 100.0, 1) - 100.0, 0.0001)
			if not is_equal_approx(got_d, want_d) or not is_equal_approx(got_m, want_m) or got_d + got_m > 10.0001 or not is_equal_approx(rw_d, want_d / 100.0) or not is_equal_approx(rw_m, want_m):
				cap_mismatch.append({"suit": sid, "want": [want_d, want_m], "got": [got_d, got_m], "rw": [rw_d, rw_m]})
		else:
			ce_cnt += 1
			# 拆前：ENABLED=false
			XTianqiSuitFixed.ENABLED = false
			_equip_records(a, [rec])
			var before := _snapshot(a, s)
			# 拆后：ENABLED=true
			XTianqiSuitFixed.ENABLED = true
			_equip_records(a, [rec])
			var after := _snapshot(a, s)
			if before != after:
				combat_mismatch.append({"suit": sid, "before": before, "after": after})
		# 剥离验证：不在 XEquipSuits.active，而在 XTianqiSuitFixed.active_suits
		var defs: Array = XDB.table("EquipSuits")
		var orig_bs: Array = defs[sid].bonuses
		var in_suit := XEquipSuits.active(a).any(func(b): return orig_bs.any(func(ob): return is_same(b, ob)))
		var in_fixed := XTianqiSuitFixed.active_suits(a).has(sid)
		if in_suit or not in_fixed:
			strip_fail.append({"suit": sid, "in_suit": in_suit, "in_fixed": in_fixed})
	_check("all_49_open_closed_split", open_cnt == 40 and closed_cnt == 9 and dm_cnt == 34 and ce_cnt == 15, [open_cnt, closed_cnt, dm_cnt, ce_cnt])
	_check("combat_empty_16_before_eq_after", combat_mismatch.is_empty(), combat_mismatch.slice(0, 3))
	_check("drop_money_33_capped_le10", cap_mismatch.is_empty(), cap_mismatch.slice(0, 5))
	_check("all_49_stripped_to_fixed", strip_fail.is_empty(), strip_fail.slice(0, 3))

	# 二b、T717（D308）验收 2：#3/#215/#216/#219 四套双计去重，XTianqiDrop.sources_of 与 XTianqiMoney.income_bonus 不再重复算
	var dedup_specs := [
		{"sid": 3, "aid": 240, "sks": [277], "want_d": 7.0, "want_m": 0.0},
		{"sid": 215, "aid": 4369, "sks": [277, 281], "want_d": 10.0, "want_m": 0.0},
		{"sid": 216, "aid": 4374, "sks": [351], "want_d": 5.0, "want_m": 5.0},
		{"sid": 219, "aid": 2988, "sks": [4818], "want_d": 10.0, "want_m": 0.0},
		{"sid": 219, "aid": 4382, "sks": [4818], "want_d": 10.0, "want_m": 0.0},
	]
	_equip_records(a, [])
	var bare_src_n := XTianqiDrop.sources_of(a).size()
	var dedup_bad := []
	for sp in dedup_specs:
		var rec_d := _db_gear("armor", int(sp.aid))
		# 开关开（D308 现态）：去掉双计技能，drop 来源只增 1 条「固有特效」，money 不叠技能 passiveGRUP
		XTianqiSuitFixed.ENABLED = true
		_equip_records(a, [rec_d])
		var nsk := a.native_skill_ids()
		var has_dup_sk := (sp.sks as Array).any(func(skid): return nsk.has(int(skid)))
		var srcs := XTianqiDrop.sources_of(a)
		var fixed_srcs := srcs.filter(func(x): return str(x.name) == XTianqiSuitFixed.LABEL_DROP_SRC)
		var suit_srcs := srcs.filter(func(x): return str(x.name) == "套装")
		var d_inc := snappedf(XTianqiDrop.party_bonus(s, [a]) - bare_drop, 0.0001)
		var m_inc := snappedf(XTianqiMoney.income_bonus([a], s) - bare_money, 0.0001)
		# 开关关（回退态）：原版双计仍在（证明是 T717 去掉了双计）
		XTianqiSuitFixed.ENABLED = false
		_equip_records(a, [rec_d])
		var off_has_sk := (sp.sks as Array).all(func(skid): return a.native_skill_ids().has(int(skid)))
		var off_src_inc := XTianqiDrop.sources_of(a).size() - bare_src_n
		XTianqiSuitFixed.ENABLED = true
		if has_dup_sk or srcs.size() != bare_src_n + 1 or fixed_srcs.size() != 1 or not suit_srcs.is_empty() \
				or not is_equal_approx(float(fixed_srcs[0].value), float(sp.want_d)) \
				or not is_equal_approx(d_inc, float(sp.want_d)) or not is_equal_approx(m_inc, float(sp.want_m)) \
				or not off_has_sk or off_src_inc < 2:
			dedup_bad.append({"sp": sp, "has_dup_sk": has_dup_sk, "srcs": srcs, "d_inc": d_inc, "m_inc": m_inc, "off_has_sk": off_has_sk, "off_src_inc": off_src_inc})
	_check("dedup_4_suits_no_double_count", dedup_bad.is_empty(), dedup_bad)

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

	# 3b. 其余代表状态套（#194 魔星 St630、#113 割魂刀 St648、#67 眼罩 St5）全归 equip 桶
	var st_bucket_bad := []
	for pair in [[4094, "armor", 630], [1071, "weapon", 648], [1611, "armor", 5]]:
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

	# 3c. 技能单件套（#24 饮魔 Skill 586）：归 equip 桶；#3 幸运7 掉率来源名改为「固有特效」且压线直出 +7%（不落档、无重复技能）；
	# 未进 skill_rework 的单件套技能继续受 nine_off_skill／nine_off_suit_skill 管束
	var yinmo := _db_gear("armor", 632)
	var sk586 := XDB.rec("Skills", 586)
	XTianqiSuitFixed.ENABLED = true
	_equip_records(a, [yinmo])
	_check("yinmo24_skill_bucket_equip", XTianqiLedger.bucket_of(sk586, a) == "equip", XTianqiLedger.bucket_of(sk586, a))
	var luck7 := _db_gear("armor", 240)
	_equip_records(a, [luck7])
	var luck_srcs := XTianqiDrop.sources_of(a)
	var has_fixed_drop := luck_srcs.any(func(x): return str(x.name) == XTianqiSuitFixed.LABEL_DROP_SRC and is_equal_approx(float(x.value), 7.0))
	var has_suit_drop := luck_srcs.any(func(x): return str(x.name) == "套装")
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
	# 返修 R1（P3-1）＋T717 验收 4：48 套有效果套标题逐套扫无占位，5 套改名生效，#172 无固有数值省略空标题，压线与去双计后详情与表值一致
	var lines_of := func(kind: String, gid: int) -> Array:
		var hb := VBoxContainer.new()
		add_child(hb)
		XGearInfo.details(hb, _db_gear(kind, gid), a)
		var ls := []
		for ch in hb.get_children():
			if ch is Label:
				ls.append((ch as Label).text)
		hb.free()
		return ls
	var head_of := func(kind: String, gid: int) -> Array:
		return (lines_of.call(kind, gid) as Array).filter(func(t): return str(t).begins_with(XTianqiSuitFixed.LABEL_HEADER))
	var title_bad := []
	var placeholder := RegEx.create_from_string("[xX]{2}|(^|\\s)[新旧](\\s|$)")
	for k in suits_map:
		var m0t: Dictionary = suits_map[k].members[0]
		var heads: Array = head_of.call(str(m0t.kind), int(m0t.id))
		if int(k) == 172:
			if not heads.is_empty():
				title_bad.append([k, "expected_omitted", heads])
			continue
		var want := XTianqiSuitFixed.LABEL_HEADER + str(suits_map[k].get("display_name", suits_map[k].name))
		if not heads.has(want) or heads.any(func(t): return placeholder.search(str(t).trim_prefix(XTianqiSuitFixed.LABEL_HEADER)) != null):
			title_bad.append([k, heads])
	var belt_heads: Array = head_of.call("armor", 2543)
	var song_m: Dictionary = suits_map["32"].members[0]
	var song_heads: Array = head_of.call(str(song_m.kind), int(song_m.id))
	_check("gear_info_titles_no_placeholder",
		title_bad.is_empty() and belt_heads == ["固有特效：黄金，黄金！"] and song_heads == ["固有特效：凯旋"],
		[title_bad.slice(0, 5), belt_heads, song_heads])
	# T717 验收 4：5 套改名（含 #80 四件共用「寻珍」）＋ #172 空标题省略＋压线去重数值展示一致
	var rename_checks := [
		["armor", 1842, "固有特效：寻珍"],
		["armor", 1843, "固有特效：寻珍"],
		["armor", 2661, "固有特效：寻珍"],
		["armor", 2985, "固有特效：寻珍"],
		["weapon", 1657, "固有特效：先声"],
		["weapon", 1686, "固有特效：先声"],
		["weapon", 1662, "固有特效：蓄势"],
		["armor", 4127, "固有特效：蓄势"],
		["weapon", 1909, "固有特效：至臻收割"],
		["weapon", 1572, "固有特效：执念"],
	]
	var rename_bad := []
	for rc in rename_checks:
		var hs: Array = head_of.call(str(rc[0]), int(rc[1]))
		if hs != [str(rc[2])]:
			rename_bad.append([rc, hs])
	var shoe_lines: Array = lines_of.call("armor", 3985)
	var shoe_ok := not shoe_lines.any(func(t): return str(t).begins_with(XTianqiSuitFixed.LABEL_HEADER) or str(t).contains("黄金律法鞋子掉落") or str(t) == "无额外加成") \
		and shoe_lines.any(func(t): return str(t).contains("黄金律法"))
	var dm168_lines: Array = lines_of.call("weapon", 1610)
	var luck3_lines: Array = lines_of.call("armor", 240)
	var pir216_lines: Array = lines_of.call("armor", 4374)
	var detail_val_ok := dm168_lines.any(func(t): return str(t).contains("队伍精魂 +5%") and str(t).contains("队伍掉率 +5%")) \
		and luck3_lines.any(func(t): return str(t) == "队伍掉率 +7%") and not luck3_lines.any(func(t): return str(t).contains("获得 ")) \
		and pir216_lines.any(func(t): return str(t).contains("队伍精魂 +5%") and str(t).contains("队伍掉率 +5%")) and not pir216_lines.any(func(t): return str(t).contains("获得 "))
	_check("gear_info_renames_and_hide_empty172", rename_bad.is_empty() and shoe_ok and detail_val_ok, [rename_bad, shoe_lines, dm168_lines, luck3_lines, pir216_lines])

	# 4e'. T717 返修 R1（P2-1）：正式详情入口 XHelpCard.detail_rows（装备页／物品页右侧详情）与说明卡 content
	var esc_re := RegEx.create_from_string("\\\\(?:lock|c|C|rgb|col)\\[\\d+\\]")
	var drm_re := RegEx.create_from_string(XTianqiSuitFixed.DROP_MONEY_FRAG)
	var hc_of := func(kind: String, gid: int, card := false) -> Array:
		var g := _db_gear(kind, gid)
		var rs: Array = XHelpCard.content(g) if card else XHelpCard.detail_rows(g, 392.0)
		return rs.map(func(r): return esc_re.sub(str(r[0]), "", true))
	var hc_bad := []
	for k in suits_map:
		var ent: Dictionary = suits_map[k]
		var want := XTianqiSuitFixed.LABEL_HEADER + str(ent.get("display_name", ent.name)) + "（"
		var eff: Dictionary = ent.get("effects", {})
		for mem in ent.members:
			var rs: Array = hc_of.call(str(mem.kind), int(mem.id))
			var heads := rs.filter(func(t): return str(t).contains(XTianqiSuitFixed.LABEL_HEADER))
			if int(k) == 172:
				if not heads.is_empty():
					hc_bad.append([k, mem.id, "expected_omitted", heads])
				continue
			if heads.size() != 1 or not str(heads[0]).begins_with(want) or str(heads[0]).ends_with("（）"):
				hc_bad.append([k, mem.id, heads])
				continue
			if str(ent.category) == "drop_money":
				var exp := []
				if int(eff.get("drop_plus", 0)) > 0:
					exp.append("物品掉落率+%d%%" % int(eff.drop_plus))
				if int(eff.get("money_plus", 0)) > 0:
					exp.append("精魂掉落率+%d%%" % int(eff.money_plus))
				var stale := rs.filter(func(t): return not str(t).contains(XTianqiSuitFixed.LABEL_HEADER) and drm_re.search(str(t)) != null)
				if str(heads[0]) != want + "，".join(exp) + "）" or not stale.is_empty():
					hc_bad.append([k, mem.id, heads[0], stale])
	var hc_rename := []
	for rc in [["armor", 1842, "寻珍"], ["armor", 2985, "寻珍"], ["weapon", 1657, "先声"], ["weapon", 1686, "先声"], ["weapon", 1662, "蓄势"],
			["armor", 4127, "蓄势"], ["weapon", 1909, "至臻收割"], ["weapon", 1572, "执念"]]:
		var rs: Array = hc_of.call(str(rc[0]), int(rc[1]))
		if not rs.any(func(t): return str(t).begins_with(XTianqiSuitFixed.LABEL_HEADER + str(rc[2]) + "（")):
			hc_rename.append([rc, rs])
	var hc_1842: Array = hc_of.call("armor", 1842)
	var hc_4374: Array = hc_of.call("armor", 4374)
	var hc_4382: Array = hc_of.call("armor", 4382)
	var hc_240: Array = hc_of.call("armor", 240)
	var hc_3985: Array = hc_of.call("armor", 3985)
	XTianqiSuitFixed.ENABLED = false
	var hc_3985_off: Array = hc_of.call("armor", 3985)
	var hc_1842_off: Array = hc_of.call("armor", 1842)
	XTianqiSuitFixed.ENABLED = true
	var hc_card_1842: Array = hc_of.call("armor", 1842, true)
	var hc_val_ok := hc_1842.has("固有特效：寻珍（物品掉落率+10%）") \
		and hc_1842.any(func(t): return str(t).contains("谐角之冠(凡技伤害 +35%)")) \
		and hc_4374.has("固有特效：海贼王（物品掉落率+5%，精魂掉落率+5%）") \
		and not hc_4374.any(func(t): return str(t).contains("被动") or str(t).contains("幸运-1000") or str(t).contains("海盗财宝")) \
		and hc_4382.has("固有特效：欧鳇（物品掉落率+10%）") and not hc_4382.any(func(t): return str(t).contains("被动")) \
		and hc_240.has("固有特效：幸运7（物品掉落率+7%）") and not hc_240.any(func(t): return str(t).contains("被动"))
	# #172 黄金律法之鞋：无固有数值不补标题，T719 去掉无实效的「物品掉落+30%」，同行全属性伤害／爆伤与多件套 183 说明照旧；关开关回原样
	var hc_shoe_ok := hc_3985.any(func(t): return str(t).contains("套装(5)")) \
		and hc_3985.any(func(t): return str(t).strip_edges() == "特效：全属性伤害+15%，爆伤+15%") \
		and not hc_3985.any(func(t): return str(t).contains(XTianqiSuitFixed.LABEL_HEADER) or str(t).contains("黄金律法鞋子掉落") or str(t).contains("物品掉落")) \
		and hc_3985_off.any(func(t): return str(t).contains("物品掉落+30%"))
	var hc_off_ok := not hc_1842_off.any(func(t): return str(t).contains(XTianqiSuitFixed.LABEL_HEADER)) \
		and hc_1842_off.any(func(t): return str(t).contains("物品掉落率+20%"))
	_check("help_card_detail_rows_fixed_suits", hc_bad.is_empty() and hc_rename.is_empty(), [hc_bad.slice(0, 5), hc_rename.slice(0, 3)])
	_check("help_card_detail_rows_values_dedup_172", hc_val_ok and hc_shoe_ok and hc_off_ok and hc_card_1842.has("固有特效：寻珍（物品掉落率+10%）"),
		[hc_1842, hc_4374, hc_4382, hc_240, hc_3985, hc_1842_off, hc_card_1842])

	# 4g. T717 返修 R2（P2-2）：收割者（W1562，#161 drop_money）合入独立掉落 Mod 词缀（W148，Mod特效:物品掉落+20%、ShareLearnSkill 4822）。
	# 单件套成员自己的旧掉落文案照清，词缀的那行整行保留；XSkillShare.refresh 后 sources_of 认这条词缀，详情也看得到它。
	var reaper := XGear.template("weapon", 1562)
	var mod148 := XDB.rec("Weapons", 148)
	reaper["affixIds"] = [{"table": "Weapons", "id": 148, "kind": "suffix"}]
	XGear.combine(reaper, mod148, "suffix")
	_equip_records(a, [reaper])
	var share_rec := {}
	XSkillShare.refresh(s, share_rec)
	var reaper_srcs := XTianqiDrop.sources_of(a)
	var mod_src_ok := a.skill_ids.has(4822) and reaper_srcs.any(func(x): return str(x.name) == str(XDB.rec("Skills", 4822).get("name", "")))
	var rp_rows: Array = XHelpCard.detail_rows(reaper, 392.0).map(func(r): return esc_re.sub(str(r[0]), "", true))
	var rp_view := str(XTianqiSuitFixed.note_view(reaper).get("note", ""))
	var mod_line_ok := rp_view.contains("text=\\c[10]Mod特效:物品掉落+20% size=") and rp_rows.has("Mod特效：物品掉落+20%") \
		and not rp_rows.any(func(t): return str(t).strip_edges() == "Mod特效:" or str(t).strip_edges() == "Mod特效：")
	var own_strip_ok := rp_rows.has("固有特效：收割（物品掉落率+10%）") and rp_rows.any(func(t): return str(t).ends_with("收割(攻击次数+1)")) \
		and not rp_rows.any(func(t): return str(t).contains("物品掉落+50"))
	_check("r2_independent_mod_affix_kept", mod_src_ok and mod_line_ok and own_strip_ok, [mod_src_ok, rp_rows, reaper_srcs])
	_equip_records(a, [])
	XSkillShare.refresh(s, share_rec)

	# 4h. T717 返修 R2（P3-2）：14 套战斗类固有特效写实际效果（COMBAT_DESC），不复用状态名、技能标签；数对得上代码
	var combat_ids := []
	for k in suits_map:
		if str(suits_map[k].category) == "combat":
			combat_ids.append(int(k))
	combat_ids.sort()
	var desc_ids: Array = XTianqiSuitFixed.COMBAT_DESC.keys()
	desc_ids.sort()
	var cd_bad := []
	for sid in combat_ids:
		var ent: Dictionary = suits_map[str(sid)]
		var want := XTianqiSuitFixed.LABEL_HEADER + str(ent.get("display_name", ent.name)) + "（" + XTianqiSuitFixed.combat_desc(sid) + "）"
		for mem in ent.members:
			var rs: Array = hc_of.call(str(mem.kind), int(mem.id))
			var heads := rs.filter(func(t): return str(t).contains(XTianqiSuitFixed.LABEL_HEADER))
			if heads != [want] or str(heads[0]).contains("状态 ") or str(heads[0]).contains("获得 "):
				cd_bad.append([sid, mem.id, heads, want])
	var eff_amt := func(st: int) -> float:
		for e in XDB.rec("States", st).get("effects", []):
			if str(e.get("op", "")) == "gain_resource":
				return float(e.amount)
		return -1.0
	var sx := [0, 0, 0, 0, 0, 0, 0, 0]
	for st in [699, 700]:
		var pe := XTianqiBase.abs_entry("state_shuxing", st)
		for i in range(8):
			sx[i] += int(pe.new.pct[i])
	var num_ok: bool = eff_amt.call(607) == 200.0 and eff_amt.call(609) == 200.0 and eff_amt.call(857) == 50.0 \
		and str(XDB.rec("States", 50).note).contains("baseDamage = 1250") and str(XDB.rec("States", 97).note).contains("baseDamage = 5250") \
		and sx == [0, 0, -21, -21, -21, -21, -21, -21] and XTianqiBase.shuxing_on()
	_check("r2_combat_desc_real_effects", combat_ids.size() == 14 and desc_ids == combat_ids and cd_bad.is_empty() and num_ok, [combat_ids, desc_ids, cd_bad.slice(0, 5), sx])

	# 4i. T717 返修 R3（P2-3）：34 套 drop_money 全部 39 个成员逐件做成装备实例（XGear.template）走正式详情 detail_rows：
	# 标题恰 1 行且数值等于表值，其余行不再有掉率／金钱旧文案。A2664／A2984／A4110 的备注先被元素视图改写、A4514 止戈另有技能重构
	# 改写的掉率行——成员原件备注同样过 XHelpCard.gear_note_views 再定位，四件旧掉率行去掉、同行别的词条留着。
	var inst_rows := func(kind: String, gid: int) -> Array:
		return XHelpCard.detail_rows(XGear.template(kind, gid), 392.0).map(func(r): return esc_re.sub(str(r[0]), "", true))
	var inst_bad := []
	var inst_n := 0
	for k in suits_map:
		var ent: Dictionary = suits_map[k]
		if str(ent.category) != "drop_money":
			continue
		var eff: Dictionary = ent.get("effects", {})
		var exp := []
		if int(eff.get("drop_plus", 0)) > 0:
			exp.append("物品掉落率+%d%%" % int(eff.drop_plus))
		if int(eff.get("money_plus", 0)) > 0:
			exp.append("精魂掉落率+%d%%" % int(eff.money_plus))
		var want := XTianqiSuitFixed.LABEL_HEADER + str(ent.get("display_name", ent.name)) + "（" + "，".join(exp) + "）"
		for mem in ent.members:
			inst_n += 1
			var rs: Array = inst_rows.call(str(mem.kind), int(mem.id))
			var heads := rs.filter(func(t): return str(t).contains(XTianqiSuitFixed.LABEL_HEADER))
			var stale := rs.filter(func(t): return not str(t).contains(XTianqiSuitFixed.LABEL_HEADER) and drm_re.search(str(t)) != null)
			if heads != [want] or not stale.is_empty():
				inst_bad.append([k, mem.kind, mem.id, heads, stale])
	var r2664: Array = inst_rows.call("armor", 2664)
	var r2984: Array = inst_rows.call("armor", 2984)
	var r4110: Array = inst_rows.call("armor", 4110)
	var r4514: Array = inst_rows.call("armor", 4514)
	var four_ok := r2664.has("特效：天界之石(所有伤害+11%)") and r2984.has("特效：战争之旅(所有伤害+11%)") \
		and r4110.any(func(t): return str(t).strip_edges() == "特效：全属性伤害+16%，爆伤+35%") \
		and r4514.any(func(t): return str(t).contains("小毒承受伤害")) and not r4514.any(func(t): return str(t).contains("物品掉落率 +"))
	# 反证：不传视图链时这四件的旧掉率行认不出（R2 的漏点）
	var raw_miss := 0
	for gid in [2664, 2984, 4110, 4514]:
		var g4 := XHelpCard.gear_note_views(XGear.template("armor", gid))
		var nv := str(XTianqiSuitFixed.note_view(g4).get("note", ""))
		if drm_re.search(esc_re.sub(nv.replace(XTianqiSuitFixed.LABEL_HEADER, "##"), "", true).split("##")[0]) != null:
			raw_miss += 1
	_check("r3_drop_money_38_instances", inst_n == 39 and inst_bad.is_empty() and four_ok and raw_miss == 4, [inst_n, inst_bad.slice(0, 5), r2664, r4110, r4514, raw_miss])

	# 4j. T717 返修 R3（P3-2）＋T721（D310／D315）：#25／#55 不写状态原值；#24 饮魔实装后改写实际效果；
	# #135 黄金腰包按 D315 撤回自身减益（param_state 实测八项全 0、699／700 不上身），D316 改为掉率／金钱各 +5%；战斗类成员旧备注改写照旧。
	var want_desc_24 := "击杀敌人时恢复10%最大魔法，每次行动最多触发1次"
	var want_desc_135 := "物品掉落率+5%，精魂掉落率+5%"
	var r3_desc_ok := XTianqiSuitFixed.combat_desc(25) == "物理普通攻击命中时追加雷电伤害，伤害随目标雷电抗性变化" \
		and XTianqiSuitFixed.combat_desc(55) == "物理普通攻击命中时追加自然伤害，伤害随目标自然抗性变化" \
		and XTianqiSuitFixed.combat_desc(135) == "" and XTianqiSuitFixed.combat_desc(24) == want_desc_24 \
		and XTianqiSuitFixed.combat_desc(192) == "开战 TP +200" and XTianqiSuitFixed.combat_desc(193) == "开战 TP +200"
	_equip_records(a, [_db_gear("armor", 2543)])
	var belt_states := a.states().map(func(x): return int(x.get("id", 0)))
	var belt_suits := XTianqiSuitFixed.active_suits(a)
	var belt_ps := []
	for i in range(8):
		belt_ps.append(a.param_state(i, 1000.0))
	_equip_records(a, [])
	var belt_ok := belt_suits.has(135) and belt_ps == [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0] and not belt_states.has(699) and not belt_states.has(700)
	var fx_rows := {}
	for fx in [["armor", 487], ["weapon", 1662], ["armor", 4094], ["armor", 637], ["armor", 1558], ["armor", 4127], ["weapon", 1657]]:
		fx_rows[fx[1]] = inst_rows.call(str(fx[0]), int(fx[1]))
	var fx_ok: bool = fx_rows[487].has("特效：缝合(造成的生命伤害+5%)") and not fx_rows[487].any(func(t): return str(t).contains("暴击伤害+5%")) \
		and fx_rows[1662].has("特效：开战 TP +200") and not fx_rows[1662].any(func(t): return str(t).contains("+75")) \
		and fx_rows[1662].any(func(t): return str(t).contains("暴击降低目标50W的物抗")) \
		and fx_rows[4094].any(func(t): return str(t).strip_edges() == "特效：回合结束时恢复 25% 魔法与 25 TP") \
		and fx_rows[4094].any(func(t): return str(t).contains("技能消耗-50%")) \
		and fx_rows[637].has("特效：雷鸣符文附魔(物理普通攻击命中时追加雷电伤害，伤害随目标雷电抗性变化)") \
		and fx_rows[1558].any(func(t): return str(t).contains("狂风符文附魔(物理普通攻击命中时追加自然伤害，伤害随目标自然抗性变化)")) \
		and fx_rows[1558].any(func(t): return str(t).contains("狂风符文能量(自然伤害+8%)")) \
		and not (fx_rows[637] + fx_rows[1558]).any(func(t): return str(t).contains("1250") or str(t).contains("5250") or str(t).contains("真实")) \
		and fx_rows[4127].any(func(t): return str(t).contains("开局恢复200能量")) \
		and fx_rows[1657].any(func(t): return str(t).contains("战斗开始时恢复能量200"))
	_check("r3_combat_desc_and_member_notes", r3_desc_ok and belt_ok and fx_ok, [r3_desc_ok, belt_suits, belt_states, belt_ps, fx_rows])

	# 4k. T719＋T721（D316）：黄金腰包（A2543，#135 现为 drop_money「黄金，黄金！」）与黄金律法之鞋（A3985，#172 空套）旧掉率／精魂备注清理：
	# 黄金律法之鞋单穿无任何掉率／精魂来源（黄金腰包的实测来源见 t721_belt135_drop_money）；正式详情 detail_rows 与说明卡 content 均删净旧掉率／精魂说法，
	# 同件其他词条与合入的独立 Mod 词缀照旧保留；关开关回原样；A3985 在 ARMOR_FINAL 下经 gear_note_views 同样清净。
	_equip_records(a, [])
	var t719_bare_d := XTianqiDrop.party_bonus(s, [a])
	var t719_bare_m := XTianqiMoney.income_bonus([a], s)
	var t719_bare_n := XTianqiDrop.sources_of(a).size()
	var t719_zero_src := true
	for gid in [3985]:
		_equip_records(a, [XGear.template("armor", gid)])
		if not is_equal_approx(XTianqiDrop.party_bonus(s, [a]) - t719_bare_d, 0.0) \
				or not is_equal_approx(XTianqiMoney.income_bonus([a], s) - t719_bare_m, 0.0) \
				or XTianqiDrop.sources_of(a).size() != t719_bare_n:
			t719_zero_src = false
	_equip_records(a, [])
	var belt_det: Array = inst_rows.call("armor", 2543)
	var belt_card: Array = XHelpCard.content(XGear.template("armor", 2543)).map(func(r): return esc_re.sub(str(r[0]), "", true))
	var shoe_det: Array = inst_rows.call("armor", 3985)
	var shoe_card: Array = XHelpCard.content(XGear.template("armor", 3985)).map(func(r): return esc_re.sub(str(r[0]), "", true))
	var prev_af := XTianqiGear.ARMOR_FINAL
	XTianqiGear.ARMOR_FINAL = true
	var shoe_det_fin: Array = inst_rows.call("armor", 3985)
	XTianqiGear.ARMOR_FINAL = prev_af
	XTianqiSuitFixed.ENABLED = false
	var belt_det_off: Array = inst_rows.call("armor", 2543)
	var shoe_det_off: Array = inst_rows.call("armor", 3985)
	XTianqiSuitFixed.ENABLED = true
	var belt_mod := XGear.template("armor", 2543)
	belt_mod["affixIds"] = [{"table": "Weapons", "id": 148, "kind": "suffix"}]
	XGear.combine(belt_mod, mod148, "suffix")
	var belt_mod_rows: Array = XHelpCard.detail_rows(belt_mod, 392.0).map(func(r): return esc_re.sub(str(r[0]), "", true))
	var shoe_mod := XGear.template("armor", 3985)
	shoe_mod["affixIds"] = [{"table": "Weapons", "id": 148, "kind": "suffix"}]
	XGear.combine(shoe_mod, mod148, "suffix")
	var shoe_mod_rows: Array = XHelpCard.detail_rows(shoe_mod, 392.0).map(func(r): return esc_re.sub(str(r[0]), "", true))
	var t719_belt_ok: bool = not (belt_det + belt_card).any(func(t): return str(t).contains("物品掉落率+15%") or str(t).contains("精魂获取") or str(t).contains("黄金腰包(") or str(t).contains("重伤") or str(t).contains("鱼咒")) \
		and belt_det.any(func(t): return str(t).contains("闪避率+10%")) \
		and belt_det.any(func(t): return str(t).contains("暴击率+10%")) \
		and belt_det.any(func(t): return str(t).contains("命中率+10%")) \
		and belt_det.has("固有特效：黄金，黄金！（" + want_desc_135 + "）") \
		and belt_card.has("固有特效：黄金，黄金！（" + want_desc_135 + "）") \
		and belt_det_off.any(func(t): return str(t).contains("物品掉落率+15%") and str(t).contains("精魂获取率+30%")) \
		and belt_mod_rows.has("Mod特效：物品掉落+20%") and not belt_mod_rows.any(func(t): return str(t).contains("物品掉落率+15%"))
	var t719_shoe_ok: bool = not (shoe_det + shoe_card).any(func(t): return str(t).contains("物品掉落") or str(t).contains(XTianqiSuitFixed.LABEL_HEADER)) \
		and shoe_det.any(func(t): return str(t).strip_edges() == "特效：全属性伤害+15%，爆伤+15%") \
		and shoe_card.any(func(t): return str(t).strip_edges() == "特效：全属性伤害+15%，爆伤+15%") \
		and shoe_det.any(func(t): return str(t).contains("闪避、魔闪+15%")) \
		and shoe_det.any(func(t): return str(t).contains("套装(5)")) \
		and shoe_det.any(func(t): return str(t).contains("套装(3)")) \
		and shoe_det_fin.any(func(t): return str(t).strip_edges() == "特效：全属性伤害+2%，爆伤+15%") \
		and not shoe_det_fin.any(func(t): return str(t).contains("物品掉落")) \
		and shoe_det_off.any(func(t): return str(t).contains("物品掉落+30%")) \
		and shoe_mod_rows.has("Mod特效：物品掉落+20%") and not shoe_mod_rows.any(func(t): return str(t).contains("物品掉落+30%"))
	_check("t719_belt_and_law_shoe_stale_drop_cleaned", t719_zero_src and t719_belt_ok and t719_shoe_ok,
		[t719_zero_src, t719_belt_ok, t719_shoe_ok, belt_det, shoe_det, shoe_det_fin, belt_mod_rows, shoe_mod_rows])

	# 4k2. T721（D316 方案丙）：#135 黄金腰包固有特效「黄金，黄金！」＝掉率、金钱各 +5%，走 XTianqiDrop.sources_of／XTianqiMoney.income_bonus 的单件套来源，不另起一套、不双计。
	_equip_records(a, [])
	var d135_bare := XTianqiDrop.party_bonus(s, [a])
	var m135_bare := XTianqiMoney.income_bonus([a], s)
	var src135_bare := XTianqiDrop.sources_of(a).size()
	_equip_records(a, [XGear.template("armor", 2543)])
	var d135_src: Array = XTianqiDrop.sources_of(a).filter(func(x): return str(x.name) == XTianqiSuitFixed.LABEL_DROP_SRC)
	var d135_gain := XTianqiDrop.party_bonus(s, [a]) - d135_bare
	var m135_gain := XTianqiMoney.income_bonus([a], s) - m135_bare
	var src135_n := XTianqiDrop.sources_of(a).size() - src135_bare
	var st135 := a.states().map(func(x): return int(x.get("id", 0)))
	var ps135 := []
	for i in range(8):
		ps135.append(a.param_state(i, 1000.0))
	XTianqiSuitFixed.ENABLED = false
	var d135_off := XTianqiDrop.party_bonus(s, [a]) - d135_bare
	XTianqiSuitFixed.ENABLED = true
	_equip_records(a, [])
	_check("t721_belt135_drop_money", d135_src.size() == 1 and is_equal_approx(float(d135_src[0].value), 5.0) and src135_n == 1 \
		and is_equal_approx(d135_gain, 5.0) and is_equal_approx(m135_gain, 5.0) \
		and not st135.has(699) and not st135.has(700) and ps135 == [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
		[d135_src, src135_n, d135_gain, m135_gain, st135, ps135, d135_off])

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
		"blade_belt_hongmo_mech": [_db_gear("weapon", 1071), _db_gear("armor", 1611), _db_gear("armor", 4438), _db_gear("armor", 4439), _db_gear("armor", 4440)],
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

	# 4l. T721（D310）验收 1：#24 饮魔击杀敌人恢复 10% 最大魔法（每次行动最多触发 1 次），含直杀、AOE 多杀去重、
	# 序列 IMMORTAL 延迟确认与自动复活不触发、追加出手击杀与防双触发、死亡／友方／尸体不触发、关开关回退。
	var lg24 := _logic(true)
	var s24 := lg24.state
	var u24: XActor = s24.actor(_ids()[0])
	var ally24: XActor = s24.actor(_ids()[1])
	_equip_records(u24, [_db_gear("armor", 632)])
	u24.recover_all()
	var mmp24 := u24.mmp
	var want_gain24 := floorf(mmp24 * float(XTianqiSuitFixed.KILL_MP_PCT) / 100.0)
	var mk_prog := func(val: float) -> Dictionary:
		return {"version": 1, "status": "pure", "capabilities": [], "locals": [],
			"steps": [{"op": "expr", "pos": 0, "value": {"op": "literal", "pos": 0, "value": val}}], "result": "completion"}
	var lethal_sk := {"id": 99993, "scope": 1, "hitType": 0, "damage": {"type": 1, "elementId": 1, "critical": false, "variance": 0, "formula": "99999999", "formulaProgram": mk_prog.call(99999999.0)},
		"effects": [], "stypeId": 1, "mpCost": 0, "tpCost": 0, "note": ""}
	var aoe_lethal := {"id": 99994, "scope": 2, "hitType": 0, "damage": {"type": 1, "elementId": 1, "critical": false, "variance": 0, "formula": "99999999", "formulaProgram": mk_prog.call(99999999.0)},
		"effects": [], "stypeId": 1, "mpCost": 0, "tpCost": 0, "note": ""}
	var chip_sk := {"id": 99995, "scope": 1, "hitType": 0, "damage": {"type": 1, "elementId": 1, "critical": false, "variance": 0, "formula": "1", "formulaProgram": mk_prog.call(1.0)},
		"effects": [], "stypeId": 1, "mpCost": 0, "tpCost": 0, "note": ""}
	# (1) 独立 apply 直接击杀回 10% 最大魔法；再杀一次到满蓝截顶不超过 mmp
	XTianqiSuitFixed.start(lg24)
	var e24_a: XEnemy = lg24.enemies[0]
	e24_a.recover_all()
	e24_a.hp = 10.0
	u24.mp = 0.0
	lg24.apply(u24, lethal_sk, e24_a)
	var direct_mp := u24.mp
	# 截顶测试
	e24_a.recover_all()
	e24_a.hp = 10.0
	u24.mp = mmp24 - 1.0
	lg24.apply(u24, lethal_sk, e24_a)
	var cap_mp := u24.mp
	# (2) 一次行动 AOE 同时击杀多名敌人：仅触发 1 次
	var e24_b := XEnemy.new().setup(int(e24_a.enemy_id), 0)
	e24_b.recover_all()
	lg24.enemies = [e24_a, e24_b]
	e24_a.recover_all()
	e24_a.hp = 10.0
	e24_b.hp = 10.0
	u24.mp = 0.0
	XTianqiSuitFixed.begin_action(lg24, u24)
	lg24.apply(u24, aoe_lethal, e24_a)
	lg24.apply(u24, aoe_lethal, e24_b)
	XTianqiSuitFixed.end_action(lg24, u24)
	var aoe_mp := u24.mp
	# (3) 序列 IMMORTAL 下打到 0 血，end_action 解除不死真死后回 1 次；若目标被救活（未死）则不触发
	e24_a.recover_all()
	e24_a.hp = 10.0
	e24_a.immortal = true
	u24.mp = 0.0
	XTianqiSuitFixed.begin_action(lg24, u24)
	lg24.apply(u24, lethal_sk, e24_a)
	var imm_mid_mp := u24.mp
	e24_a.immortal = false
	e24_a.add_state(1)
	XTianqiSuitFixed.end_action(lg24, u24)
	var imm_end_mp := u24.mp
	# 救活不触发
	e24_a.recover_all()
	e24_a.hp = 10.0
	e24_a.immortal = true
	u24.mp = 0.0
	XTianqiSuitFixed.begin_action(lg24, u24)
	lg24.apply(u24, lethal_sk, e24_a)
	e24_a.immortal = false
	e24_a.hp = 50.0
	XTianqiSuitFixed.end_action(lg24, u24)
	var saved_mp := u24.mp
	# (4) 追加出手击杀：主行动未杀、追加击杀回 1 次；主行动已杀、追加击杀不双触发
	e24_a.recover_all()
	e24_a.hp = 10000.0
	u24.mp = 0.0
	XTianqiSuitFixed.begin_action(lg24, u24)
	lg24.apply(u24, chip_sk, e24_a)
	XTianqiSuitFixed.end_action(lg24, u24)
	var fu_before := u24.mp
	XTianqiSuitFixed.followup_kill(lg24, u24)
	var fu_after := u24.mp
	XTianqiSuitFixed.followup_kill(lg24, u24)
	var fu_twice := u24.mp
	# (5) 非敌人（友方）、已死目标、攻击者已死均不触发
	u24.mp = 0.0
	ally24.hp = 10.0
	lg24.apply(u24, lethal_sk, ally24)
	var ally_kill_mp := u24.mp
	ally24.recover_all()
	e24_a.add_state(1)
	e24_a.hp = 0.0
	lg24.apply(u24, lethal_sk, e24_a)
	var corpse_mp := u24.mp
	# (6) 关开关 ENABLED=false 不触发
	XTianqiSuitFixed.ENABLED = false
	e24_a.recover_all()
	e24_a.hp = 10.0
	u24.mp = 0.0
	lg24.apply(u24, lethal_sk, e24_a)
	var off24_mp := u24.mp
	XTianqiSuitFixed.ENABLED = true
	var stats24 := XTianqiSuitFixed.battle_stats(lg24)
	var yinmo_ok := want_gain24 > 0.0 and is_equal_approx(direct_mp, want_gain24) and is_equal_approx(cap_mp, mmp24) \
		and is_equal_approx(aoe_mp, want_gain24) and imm_mid_mp == 0.0 and is_equal_approx(imm_end_mp, want_gain24) \
		and saved_mp == 0.0 and fu_before == 0.0 and is_equal_approx(fu_after, want_gain24) and is_equal_approx(fu_twice, want_gain24) \
		and ally_kill_mp == 0.0 and corpse_mp == 0.0 and off24_mp == 0.0 and int(stats24.triggers) == 5
	_check("t721_yinmo24_kill_mp_recovery", yinmo_ok, [want_gain24, direct_mp, cap_mp, aoe_mp, imm_mid_mp, imm_end_mp, saved_mp, fu_before, fu_after, fu_twice, ally_kill_mp, corpse_mp, off24_mp, stats24])

	# 4l2. T721 R2（P1-1／P1-2）：正式动作入口边界回归：
	# (1) 芙空红光路正式 act() 俯冲：主目标＋两只副目标被主段与派生溅射同杀，整次行动只回 1 次（防派生 execute 重置回魔上限）；
	#     第二次独立行动主目标存活、两只副目标被派生溅射同杀，同样只再回 1 次（验证两次独立行动各自触发＋两段派生去重）；
	# (2) 双段序列 IMMORTAL 延迟阵亡：正式 act() 与事件强制行动 _forced_run() 均在收尾确认阵亡后回 1 次；
	# (3) 正式 act() 与 _forced_run() 打中带自动复活（状态 1164 疯癫韧性1）的敌人，敌人复活存活时回魔为 0。
	var prev_unlock: Dictionary = XTianqiPlaceholders.unlock_override.duplicate()
	XTianqiPlaceholders.unlock_override = {181: true}
	var s_fk := XTianqi.start_new_game(3, "lianyu", [_ids()[0], _ids()[1], _ids()[2]])
	XTianqi.take_pending()
	XState.current = s_fk
	s_fk.party.clear()
	s_fk.battle_slots.clear()
	XTianqi._joining = true
	s_fk.add_actor(181)
	XTianqi._joining = false
	var fk_a: XActor = s_fk.actor(181)
	fk_a.change_level(50)
	XTianqiFukong.set_fukong_route(fk_a, "red")
	_equip_records(fk_a, [_db_gear("armor", 632)])
	var lg_fk := XBattleLogic.new()
	lg_fk.elite_roll = 100.0
	lg_fk.setup(2, s_fk)
	var fk_e0: XEnemy = lg_fk.enemies[0]
	var fk_e1 := XEnemy.new().setup(int(fk_e0.enemy_id), 1)
	var fk_e2 := XEnemy.new().setup(int(fk_e0.enemy_id), 2)
	lg_fk.enemies = [fk_e0, fk_e1, fk_e2]
	fk_a.recover_all()
	var want_fk := floorf(fk_a.mmp * float(XTianqiSuitFixed.KILL_MP_PCT) / 100.0)
	var dive_sk := XDB.rec("Skills", XTianqiFukongRed.DIVE)
	# 行动 1：3 敌全 1 血，俯冲主段＋两段派生全杀，只回 1 次
	for fe in [fk_e0, fk_e1, fk_e2]:
		fe.recover_all()
		fe.hp = 1.0
	XTianqiSuitFixed.start(lg_fk)
	lg_fk.turn = 1
	lg_fk._acted = {}
	fk_a.cooldowns.clear()
	XTianqiFukongRed.enter_airborne(lg_fk, fk_a)
	fk_a.mp = fk_a.mmp * 0.5
	var logs1 := lg_fk.act(fk_a, dive_sk, fk_e0)
	var fk_all_dead := fk_e0.is_dead() and fk_e1.is_dead() and fk_e2.is_dead()
	var fk_st1 := XTianqiSuitFixed.battle_stats(lg_fk)
	# 行动 2：主目标高血存活，两只副目标 1 血均被派生溅射击杀，第二次独立行动只再回 1 次
	for fe in [fk_e0, fk_e1, fk_e2]:
		fe.recover_all()
	fk_e0.add_param(0, 9999999.0)
	fk_e0.param_refresh()
	fk_e0.hp = fk_e0.mhp
	fk_e1.hp = 1.0
	fk_e2.hp = 1.0
	lg_fk.turn = 2
	lg_fk._acted = {}
	fk_a.cooldowns.clear()
	XTianqiFukongRed.enter_airborne(lg_fk, fk_a)
	fk_a.mp = fk_a.mmp * 0.5
	var logs2 := lg_fk.act(fk_a, dive_sk, fk_e0)
	var fk_sub_only := fk_e0.is_alive() and fk_e1.is_dead() and fk_e2.is_dead()
	var fk_st2 := XTianqiSuitFixed.battle_stats(lg_fk)
	lg_fk.end_battle()
	XTianqiPlaceholders.unlock_override = prev_unlock
	var dive_ok := want_fk > 0.0 and fk_all_dead and int(fk_st1.triggers) == 1 and is_equal_approx(float(fk_st1.mp_raw), want_fk) \
		and is_equal_approx(float(fk_st1.mp_actual), want_fk) \
		and fk_sub_only and int(fk_st2.triggers) == 2 and is_equal_approx(float(fk_st2.mp_raw), want_fk * 2.0) \
		and is_equal_approx(float(fk_st2.mp_actual), want_fk * 2.0)
	_check("t721_yinmo24_formal_dive_and_independent_actions", dive_ok, [
		want_fk, fk_all_dead, fk_st1, fk_sub_only, fk_st2,
		lg_fk.actors.size(), dive_sk.get("id", 0), fk_e0.hp, fk_e1.hp, fk_e2.hp, logs1.size(), logs2.size(),
	])

	# 双段序列 IMMORTAL 延迟阵亡（act vs _forced_run）＋自动复活（状态 1164 疯癫韧性1）不回魔
	XState.current = s24
	var seq_lethal := {
		"id": 99996, "scope": 1, "hitType": 0,
		"damage": {"type": 1, "elementId": 1, "critical": false, "variance": 0, "formula": "99999999", "formulaProgram": mk_prog.call(99999999.0)},
		"effects": [], "stypeId": 1, "mpCost": 0, "tpCost": 0, "note": "",
		"yepSeq": {
			"setup": [["IMMORTAL", ["TARGETS", "TRUE"]]],
			"whole": [],
			"target": [["ACTION EFFECT"], ["ACTION EFFECT"]],
			"follow": [],
			"finish": [["IMMORTAL", ["TARGETS", "FALSE"]]],
		},
	}
	lg24.enemies = [e24_a]
	XTianqiSuitFixed.start(lg24)
	e24_a.recover_all()
	e24_a.hp = 10.0
	u24.recover_all()
	u24.mp = 0.0
	lg24.act(u24, seq_lethal, e24_a)
	var act_seq_dead := e24_a.is_dead()
	var act_seq_mp := u24.mp
	var act_seq_tr := int(XTianqiSuitFixed.battle_stats(lg24).triggers)
	e24_a.recover_all()
	e24_a.hp = 10.0
	u24.mp = 0.0
	lg24._forced_run(u24, seq_lethal, e24_a, null)
	var force_seq_dead := e24_a.is_dead()
	var force_seq_mp := u24.mp
	var force_seq_tr := int(XTianqiSuitFixed.battle_stats(lg24).triggers)
	# 自动复活（状态 1164 疯癫韧性1，<Permanent> 必触发 deselect 复活）：正式 act() 与 _forced_run() 打至 0 血当场复活，饮魔均不回魔
	e24_a.recover_all()
	e24_a.add_state(1164)
	e24_a.hp = 10.0
	u24.mp = 0.0
	lg24.act(u24, lethal_sk, e24_a)
	var rev_act_alive := e24_a.is_alive() and not e24_a.state_ids.has(1164)
	var rev_act_mp := u24.mp
	var rev_act_tr := int(XTianqiSuitFixed.battle_stats(lg24).triggers)
	e24_a.recover_all()
	e24_a.add_state(1164)
	e24_a.hp = 10.0
	u24.mp = 0.0
	lg24._forced_run(u24, lethal_sk, e24_a, null)
	var rev_force_alive := e24_a.is_alive() and not e24_a.state_ids.has(1164)
	var rev_force_mp := u24.mp
	var rev_force_tr := int(XTianqiSuitFixed.battle_stats(lg24).triggers)
	var formal_edge_ok := act_seq_dead and is_equal_approx(act_seq_mp, want_gain24) and act_seq_tr == 1 \
		and force_seq_dead and is_equal_approx(force_seq_mp, want_gain24) and force_seq_tr == 2 \
		and rev_act_alive and rev_act_mp == 0.0 and rev_act_tr == 2 \
		and rev_force_alive and rev_force_mp == 0.0 and rev_force_tr == 2
	_check("t721_yinmo24_forced_action_and_auto_revive", formal_edge_ok, [
		want_gain24, act_seq_dead, act_seq_mp, act_seq_tr,
		force_seq_dead, force_seq_mp, force_seq_tr,
		rev_act_alive, rev_act_mp, rev_act_tr,
		rev_force_alive, rev_force_mp, rev_force_tr,
	])
	XState.current = s

	# 4m. T721（D310／D315／R2 P2-1）：#24 饮魔固有特效说明在正式详情（detail_rows／content）与旧详情（XGearInfo.details）均为实际效果，
	# 去掉底材同名旧元素增伤备注（所有元素伤害+12%），保留攻击速度+3 与合入独立词缀；关开关只收起固有特效（底材那句旧元素增伤写了没能力，T936 起启封不显示）；
	# #135 黄金腰包 D316 改为「黄金，黄金！」掉率／金钱各 +5%，同样无内部字眼。
	var y_det: Array = inst_rows.call("armor", 632)
	var y_card: Array = XHelpCard.content(XGear.template("armor", 632)).map(func(r): return esc_re.sub(str(r[0]), "", true))
	var y_old: Array = lines_of.call("armor", 632)
	var b_old: Array = lines_of.call("armor", 2543)
	XTianqiSuitFixed.ENABLED = false
	var y_det_off: Array = inst_rows.call("armor", 632)
	var y_card_off: Array = XHelpCard.content(XGear.template("armor", 632)).map(func(r): return esc_re.sub(str(r[0]), "", true))
	XTianqiSuitFixed.ENABLED = true
	var y_mod := XGear.template("armor", 632)
	y_mod["affixIds"] = [{"table": "Weapons", "id": 148, "kind": "suffix"}]
	XGear.combine(y_mod, mod148, "suffix")
	var y_mod_rows: Array = XHelpCard.detail_rows(y_mod, 392.0).map(func(r): return esc_re.sub(str(r[0]), "", true))
	var no_yinmo_bad := func(arr: Array) -> bool:
		return not arr.any(func(t): return str(t).contains("暂无实际战斗效果") or str(t).contains("天启篇") or str(t).contains("所有元素伤害+12%") or str(t).contains("饮魔("))
	var no_internal := func(arr: Array) -> bool:
		return not arr.any(func(t): return str(t).contains("天启篇"))
	var desc721_ok: bool = y_det.has("固有特效：饮魔（" + want_desc_24 + "）") \
		and y_card.has("固有特效：饮魔（" + want_desc_24 + "）") \
		and y_det.any(func(t): return str(t).contains("攻击速度+3")) \
		and y_card.any(func(t): return str(t).contains("攻击速度+3")) \
		and y_old.has("击倒敌人时恢复 10% 最大魔法，每次行动最多触发 1 次") \
		and no_yinmo_bad.call(y_det) and no_yinmo_bad.call(y_card) \
		and not (y_det_off + y_card_off).any(func(t): return str(t).contains("所有元素伤害+12%") or str(t).contains("固有特效：饮魔")) \
		and y_mod_rows.has("Mod特效：物品掉落+20%") and no_yinmo_bad.call(y_mod_rows) \
		and no_internal.call(belt_det) and no_internal.call(belt_card)
	_check("t721_combat_desc_player_text", desc721_ok, [y_det, y_card, y_det_off, y_mod_rows, y_old, b_old])

	# 五、西游档零改动（XTianqi.active == false）：全 49 套逐套核对快照相等＋原版详情标题不动
	var lg_xy := _logic(false)
	var s_xy := lg_xy.state
	var b_xy: XActor = s_xy.actor(_ids()[0])
	_check("xiyou_inactive", not XTianqi.active(s_xy) and not XTianqiSuitFixed.on(b_xy))
	var xy_bad := []
	for sid in sids:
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
	# 西游档详情页照旧显示原名「斜角之冠」与「黄金律法鞋子掉落」，不做改名或省略
	var xy_lines_of := func(kind: String, gid: int) -> Array:
		var hb := VBoxContainer.new()
		add_child(hb)
		XGearInfo.details(hb, _db_gear(kind, gid), b_xy)
		var ls := []
		for ch in hb.get_children():
			if ch is Label:
				ls.append((ch as Label).text)
		hb.free()
		return ls
	var xy_80: Array = xy_lines_of.call("armor", 1842)
	var xy_172: Array = xy_lines_of.call("armor", 3985)
	var xy_ui_ok := xy_80.any(func(t): return str(t).contains("斜角之冠")) and xy_172.any(func(t): return str(t).contains("黄金律法鞋子掉落"))
	# T717 R1／T719／T721：西游档正式详情入口（XHelpCard.detail_rows 与 content）开关开关逐行相等、不出固有特效行，两件旧备注原样保留；
	# 且西游档穿 #24 饮魔击杀不触发回魔、穿 #135 黄金腰包 param_state 保持全 0
	var xy_hc := {}
	for gk in [["armor", 632], ["armor", 1842], ["armor", 2543], ["armor", 3985], ["armor", 4374], ["armor", 240], ["armor", 487], ["weapon", 1662], ["armor", 4094], ["armor", 2664], ["armor", 4514]]:
		var gid: int = gk[1]
		var runs := []
		var card_runs := []
		for en in [false, true]:
			XTianqiSuitFixed.ENABLED = en
			var g_xy := XGear.template(str(gk[0]), gid) if gid == 632 or gid == 2664 or gid == 4514 or gid == 2543 or gid == 3985 else _db_gear(str(gk[0]), gid)
			runs.append(XHelpCard.detail_rows(g_xy, 392.0))
			if gid == 632 or gid == 2543 or gid == 3985:
				card_runs.append(XHelpCard.content(g_xy))
		XTianqiSuitFixed.ENABLED = true
		if runs[0] != runs[1] or JSON.stringify(runs[1]).contains(XTianqiSuitFixed.LABEL_HEADER):
			xy_hc[gid] = runs[1]
		if not card_runs.is_empty() and (card_runs[0] != card_runs[1] or JSON.stringify(card_runs[1]).contains(XTianqiSuitFixed.LABEL_HEADER)):
			xy_hc["card_%d" % gid] = card_runs[1]
	_equip_records(b_xy, [])
	var xy_bare_ps := []
	for i in range(8):
		xy_bare_ps.append(b_xy.param_state(i, 1000.0))
	_equip_records(b_xy, [_db_gear("armor", 2543)])
	var xy_belt_ps := []
	for i in range(8):
		xy_belt_ps.append(b_xy.param_state(i, 1000.0))
	XTianqiSuitFixed.ENABLED = false
	var xy_belt_ps_off := []
	for i in range(8):
		xy_belt_ps_off.append(b_xy.param_state(i, 1000.0))
	XTianqiSuitFixed.ENABLED = true
	_equip_records(b_xy, [_db_gear("armor", 632)])
	b_xy.recover_all()
	b_xy.mp = 0.0
	var xy_e: XEnemy = lg_xy.enemies[0]
	xy_e.recover_all()
	xy_e.hp = 10.0
	lg_xy.apply(b_xy, lethal_sk, xy_e)
	var xy_yinmo_mp := b_xy.mp
	xy_e.recover_all()
	xy_e.hp = 10.0
	b_xy.mp = 0.0
	lg_xy._forced_run(b_xy, seq_lethal, xy_e, null)
	var xy_yinmo_force_mp := b_xy.mp
	_equip_records(b_xy, [])
	var xy_632_s := JSON.stringify(XHelpCard.detail_rows(XGear.template("armor", 632), 392.0))
	var xy_2543_s := JSON.stringify(XHelpCard.detail_rows(XGear.template("armor", 2543), 392.0))
	var xy_3985_s := JSON.stringify(XHelpCard.detail_rows(XGear.template("armor", 3985), 392.0))
	xy_ui_ok = xy_ui_ok and xy_hc.is_empty() and xy_632_s.contains("所有元素伤害+12%") and xy_2543_s.contains("物品掉落率+15%") and xy_2543_s.contains("精魂获取率+30%") and xy_3985_s.contains("物品掉落+30%") \
		and xy_belt_ps == xy_bare_ps and xy_belt_ps == xy_belt_ps_off and xy_yinmo_mp == 0.0 and xy_yinmo_force_mp == 0.0
	_check("xiyou_zero_change", xy_bad.is_empty() and xy_ui_ok, [xy_bad.slice(0, 5), xy_80, xy_172, xy_bare_ps, xy_belt_ps, xy_yinmo_mp, xy_yinmo_force_mp])

	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
