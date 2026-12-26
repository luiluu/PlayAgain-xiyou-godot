extends Node
## T958 弱者专属词条掉落、深渊商人珍藏、重铸/精铸/升阶/吸取/出售保护、显示、全流程与存档专项。
## 验收：
## 1. 掉落门槛（只出武器、三阶以上、不朽及以上、掷出传说才掷 30%、占传说那一格、神话双传说只换 1 条）、队内含助力位、不卡等级、反证无弱者同种子零差异、读档不变且不挪动随机流
## 2. 59 名已开启弱者实掉覆盖（w48 莉娜默认关不掉，临时打开可掉）+ 1000 样本 30% 实测率
## 3. 深渊商人「珍藏」60 点指定弱者专属（武器组）、防具饰品不列、指定普通传说不被顶掉
## 4. 重铸、锁条重铸、武器吸取、破印升阶、旧兵精铸、异化重抽/刻印/净化、分解、出售、锁定全入口保护
## 5. 掉落提示（XDropFx + 结算页）、背包、装备卡、换装对比（本人亮、别人灰、写明归谁）
## 6. 真走一遍：打赢 → 掉出 → 背包看到 → 装上 → 战斗里生效 → 存读档 / 换档 / 战败重来都在、不串档；橙装不朽枪械完整生效
## 7. 西游档同种子零差异

const T := preload("res://modes/xiyou/core/tianqi_affix_table.gd")
const TestEnv := preload("res://tests/xiyou_test_env.gd")

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _tq_state(party_ids: Array, diff := "zhengdao", seed_val := 958001) -> XState:
	var s := XTianqi.start_new_game(3, diff, party_ids.duplicate())
	XTianqi.take_pending()
	s.orb_seed = seed_val
	s.party.clear()
	s.battle_slots = [0, 0, 0, 0, 0]
	for i in party_ids.size():
		var aid := int(party_ids[i])
		XTianqi._joining = true
		s.add_actor(aid)
		XTianqi._joining = false
		if i < 5:
			s.battle_slots[i] = aid
	s.rearrange_actors()
	s.map_id = 0
	XState.current = s
	return s


func _make_leg_weapon(s: XState, wid: int, leg_count := 1, src := "") -> Dictionary:
	var item := XGear.create("weapon", wid, s)
	var q := XTianqiAffixRoll.quality_key(item)
	var tier := XTianqiAffixRoll.tier_of(item)
	var max_slots := T.slot_count(q)
	var base_cands := XTianqiAffixRoll.layer_candidates(item, "base")
	var leg_cands := XTianqiAffixRoll.layer_candidates(item, "legendary")
	var list := []
	for i in mini(leg_count, leg_cands.size()):
		list.append({"key": str(leg_cands[i]), "tier": tier, "grade": "normal", "extra": {}})
	var bi := 0
	while list.size() < max_slots and bi < base_cands.size():
		list.append({"key": str(base_cands[bi]), "tier": tier, "grade": "normal", "extra": {}})
		bi += 1
	XTianqiAffixRoll.set_affixes(item, list)
	s.register_gear(item, src)
	return item


func _leg_count(item: Dictionary) -> int:
	return (item.get("tianqi_affixes", []) as Array).filter(
		func(a): return a is Dictionary and str(T.affix(str(a.get("key", ""))).get("layer", "")) == "legendary"
	).size()


func _find_weapon_for_actor(a: XActor, min_grade := 5, min_tier := 3) -> int:
	# 优先常用三阶以上不朽武器（覆盖全部 12 类武器）
	var sample_ids := [1422, 1415, 1428, 1429, 1412, 1416, 1427, 1434, 1410, 1411, 1413, 1419, 8301, 8304, 1859, 1870, 2002]
	for wid in sample_ids:
		var tpl := XGear.template("weapon", wid)
		if tpl.is_empty():
			continue
		if XQuality.grade(tpl) >= min_grade and XTianqiAffixRoll.tier_of(tpl) >= min_tier and XTianqiWeakAffix.actor_can_wear_weapon(a, tpl):
			return wid
	for r in XDB.table("Weapons"):
		if not (r is Dictionary) or str(r.get("name", "")) == "":
			continue
		var wid := int(r.id)
		if XTianqiWeaponRework.retired("weapon", wid):
			continue
		var tpl := XGear.template("weapon", wid)
		if XQuality.grade(tpl) >= min_grade and XTianqiAffixRoll.tier_of(tpl) >= min_tier and XTianqiWeakAffix.actor_can_wear_weapon(a, tpl):
			return wid
	return 0


func _run() -> void:
	XMessageBox.auto = true
	TestEnv.isolate("xiyou_t958_weak_affix_drop")
	_test_rules_and_counterexample()
	_test_all_weak_actors_and_rate()
	_test_abyss_merchant()
	_test_protection_entries()
	_test_ui_visibility()
	_test_full_playthrough_and_save()
	_test_cheng_immortal_gun()
	_test_xiyou_zero_diff()
	_finish()


func _test_rules_and_counterexample() -> void:
	# 1) 门槛：护甲、二阶不朽、三阶传说、无传说词条均不出专属
	var s := _tq_state([21, 55, 26, 34, 17], "zhengdao", 958101)
	s.actor(21).level = 1  # 低级角色验证不卡 req_level
	s.actor(17).level = 1  # 助力位第 5 格低级角色
	var armor_id := 0
	for r in XDB.table("Armors"):
		if r is Dictionary and str(r.get("name", "")) != "":
			var tpl := XGear.template("armor", int(r.id))
			if not tpl.is_empty() and XTianqiAffixRoll.slot_key(tpl) != "" and XQuality.grade(tpl) >= 5 and XTianqiAffixRoll.tier_of(tpl) >= 3:
				armor_id = int(r.id)
				break
	_check("armor_found", armor_id > 0, armor_id)
	if armor_id > 0:
		var arm := XGear.create("armor", armor_id, s)
		s.register_gear(arm, "test|arm")
		_check("armor_never_exclusive", not XTianqiWeakAffix.drop_eligible(arm, s) and XTianqiWeakAffix.try_drop(arm, s) == "")
	# 低级在助力位（17 克洛什 Lv1，能装弓 W1427 Lv60）：进候选！
	var bow_tpl := XGear.template("weapon", 1427)
	_check("helper_low_lv_in_candidates", XTianqiWeakAffix.drop_candidates(bow_tpl, s).has("w17"), XTianqiWeakAffix.drop_candidates(bow_tpl, s))
	# 武器类型不对（55 橙只用枪械，弓不进候选）
	_check("wrong_wtype_excluded", not XTianqiWeakAffix.drop_candidates(bow_tpl, s).has("w55"))
	# 后备栏（第 6 格不在 battle_slots[0..4]）不进候选
	XTianqi._joining = true
	s.add_actor(28)  # 桑克莱（拳套）放后备
	XTianqi._joining = false
	s.rearrange_actors()
	var fist_tpl := XGear.template("weapon", 1412)
	_check("reserve_not_in_candidates", not XTianqiWeakAffix.drop_candidates(fist_tpl, s).has("w28"), XTianqiWeakAffix.drop_candidates(fist_tpl, s))
	# 强者和 w48（莉娜默认关）不进候选
	var s_mix := _tq_state([1, 48, 2, 22], "zhengdao", 958102)
	var sword_tpl := XGear.template("weapon", 1415)
	_check("strong_and_disabled_w48_excluded", XTianqiWeakAffix.drop_candidates(sword_tpl, s_mix).is_empty(), XTianqiWeakAffix.drop_candidates(sword_tpl, s_mix))
	# 没掷出传说词条的武器不出专属，且不动 tq_rng_n
	var no_leg := _make_leg_weapon(s, 1415, 0, "test|noleg")
	var rng_n_before := int(no_leg.get("tq_rng_n", 0))
	_check("no_legendary_no_exclusive", XTianqiWeakAffix.try_drop(no_leg, s) == "" and XTianqiWeakAffix.item_key(no_leg) == "" and int(no_leg.get("tq_rng_n", 0)) == rng_n_before)
	# 二阶不朽武器（req_level < 60，如 W1573 Lv55）不出专属
	var t2_w := XGear.template("weapon", 1573)
	if not t2_w.is_empty():
		var t2_inst := _make_leg_weapon(s, 1573, 1, "test|t2")
		_check("tier2_blocked", XTianqiAffixRoll.tier_of(t2_inst) < 3 and XTianqiWeakAffix.try_drop(t2_inst, s) == "")
	# 三阶传说武器（如试锋胚，quality == chuanshuo）不出专属
	var trial_w := XTianqiBreaker.make("zhanfeng", XTianqiBreaker.TRIAL, s)
	s.register_gear(trial_w, "test|trial")
	_check("chuanshuo_blocked", XTianqiAffixRoll.quality_key(trial_w) == "chuanshuo" and XTianqiWeakAffix.try_drop(trial_w, s) == "")
	# 寻常难度（传说率 0%）掷不出传说词条也不出专属
	var s_xc := _tq_state([21, 55, 26], "xunchang", 958103)
	var xc_exc := 0
	for i in 40:
		s_xc.gain_gear("weapon", 1416, 1, "xc|%d" % i)
		if XTianqiWeakAffix.item_key(s_xc.gear[-1]) != "":
			xc_exc += 1
	_check("xunchang_zero_exclusive", xc_exc == 0, xc_exc)

	# 2) 占传说词条那一格：不朽（6槽：5+1）与神话双传说（7槽：6+1，仍留 1 条传说）
	var hit_immortal := {}
	for i in 60:
		var it := _make_leg_weapon(s, 1416, 1, "imm|%d" % i)  # 玛莎可装的 60 级不朽法杖
		var k := XTianqiWeakAffix.try_drop(it, s)
		if k != "":
			hit_immortal = it
			break
	_check("immortal_replaces_legendary_slot", not hit_immortal.is_empty() \
		and XTianqiWeakAffix.item_key(hit_immortal) == "w21" \
		and (hit_immortal.tianqi_affixes as Array).size() == 5 \
		and _leg_count(hit_immortal) == 0,
		{"key": XTianqiWeakAffix.item_key(hit_immortal), "aff": (hit_immortal.get("tianqi_affixes", []) as Array).size(), "leg": _leg_count(hit_immortal)})
	var hit_mythic := {}
	for i in 60:
		var it := _make_leg_weapon(s, 2002, 2, "myth|%d" % i)  # 80 级神话剑（玛莎可装）
		var k := XTianqiWeakAffix.try_drop(it, s)
		if k != "":
			hit_mythic = it
			break
	_check("mythic_double_legendary_replaces_only_one", not hit_mythic.is_empty() \
		and XTianqiWeakAffix.item_key(hit_mythic) == "w21" \
		and (hit_mythic.tianqi_affixes as Array).size() == 6 \
		and _leg_count(hit_mythic) == 1,
		{"key": XTianqiWeakAffix.item_key(hit_mythic), "aff": (hit_mythic.get("tianqi_affixes", []) as Array).size(), "leg": _leg_count(hit_mythic)})

	# 3) 反证：没有弱者在队时，同种子掉落逐件不变（DROP_ENABLED 开 vs 关）
	var strong_team := [1, 13, 38, 45, 70]  # 均为强者，无弱者
	XTianqiWeakAffix.DROP_ENABLED = false
	var s_off := _tq_state(strong_team, "zhengdao", 958200)
	for i in 30:
		s_off.gain_gear("weapon", 1415, 1, "counter|%d" % i)
	XTianqiWeakAffix.DROP_ENABLED = true
	var s_on := _tq_state(strong_team, "zhengdao", 958200)
	for i in 30:
		s_on.gain_gear("weapon", 1415, 1, "counter|%d" % i)
	var identical := s_off.gear.size() == s_on.gear.size()
	for i in s_off.gear.size():
		if JSON.stringify(s_off.gear[i], "", true) != JSON.stringify(s_on.gear[i], "", true):
			identical = false
			break
	_check("no_weak_same_seed_exact_match", identical and s_on.gear.size() == 30)

	# 4) 读档不变 & 不挪动别的抽样（有弱者在队 vs 无弱者在队，其余非专属槽与下一件的词条流完全不变）
	var s_r1 := _tq_state([21], "zhengdao", 958300)
	var s_r2 := _tq_state([21], "zhengdao", 958300)
	for i in 20:
		s_r1.gain_gear("weapon", 1416, 1, "reload|%d" % i)
		s_r2.gain_gear("weapon", 1416, 1, "reload|%d" % i)
	_check("reload_same_drops_exact", JSON.stringify(s_r1.gear, "", true) == JSON.stringify(s_r2.gear, "", true))
	# 对照：把弱者换成强者后，下一件防具（不出专属）和同源装备底子/基础词条流零挪动
	var s_w := _tq_state([21], "zhengdao", 958301)
	var s_nw := _tq_state([1], "zhengdao", 958301)
	for i in 10:
		s_w.gain_gear("weapon", 1416, 1, "iso|%d" % i)
		s_nw.gain_gear("weapon", 1416, 1, "iso|%d" % i)
	s_w.gain_gear("weapon", 1434, 1, "next_gun")  # 玛莎不能装枪械，验证前面出了专属后不挪动后续抽样
	s_nw.gain_gear("weapon", 1434, 1, "next_gun")
	var w_has_exc := s_w.gear.any(func(g): return XTianqiWeakAffix.item_key(g) == "w21")
	_check("isolated_rng_stream_no_drift", w_has_exc and JSON.stringify(s_w.gear[-1], "", true) == JSON.stringify(s_nw.gear[-1], "", true))


func _test_all_weak_actors_and_rate() -> void:
	# 1) 59 名已开启弱者，每人都在真 gain_gear 掉落路径上真的掉出过一次自己的专属
	var entries: Dictionary = XTianqiWeakAffix.data().get("entries", {})
	var enabled_keys := []
	for k in entries:
		if bool(entries[k].get("enabled", false)):
			enabled_keys.append(str(k))
	enabled_keys.sort()
	var dropped_ok := []
	var failed := []
	for k in enabled_keys:
		var aid := int(entries[k].get("actor", 0))
		var s := _tq_state([aid], "zhengdao", 958400 + aid)
		var a: XActor = s.actor(aid)
		var wid := _find_weapon_for_actor(a, 5, 3)
		if wid <= 0:
			failed.append("%s(no_weapon)" % k)
			continue
		var got := false
		for i in 120:
			s.gain_gear("weapon", wid, 1, "all|%s|%d" % [k, i])
			if XTianqiWeakAffix.item_key(s.gear[-1]) == k:
				got = true
				break
		if got:
			dropped_ok.append(k)
		else:
			failed.append("%s(W%d)" % [k, wid])
	_check("all_59_enabled_weak_actors_dropped", failed.is_empty() and dropped_ok.size() == enabled_keys.size(),
		{"ok": dropped_ok.size(), "total": enabled_keys.size(), "failed": failed})

	# 2) 验证 w48 莉娜默认关着不掉，临时打开测试开关也能掉（绝不改 tianqi_weak_b5b.gd）
	var s48 := _tq_state([48], "zhengdao", 958499)
	var w48_off_hits := 0
	for i in 30:
		var it := _make_leg_weapon(s48, 1416, 1, "w48off|%d" % i)
		if XTianqiWeakAffix.try_drop(it, s48) != "":
			w48_off_hits += 1
	XTianqiWeakAffix.test_entries["w48"] = (entries["w48"] as Dictionary).duplicate(true)
	XTianqiWeakAffix.test_entries["w48"]["enabled"] = true
	var w48_on_hit := false
	for i in 30:
		var it := _make_leg_weapon(s48, 1416, 1, "w48on|%d" % i)
		if XTianqiWeakAffix.try_drop(it, s48) == "w48":
			w48_on_hit = true
			break
	XTianqiWeakAffix.test_entries.erase("w48")
	_check("w48_respects_enabled_flag", w48_off_hits == 0 and w48_on_hit)

	# 3) 实测几率落在 30% 附近（1000 件掷出传说词条的三阶不朽武器样本）
	var sr := _tq_state([21, 17], "zhengdao", 958500)
	var sample_n := 1000
	var hits := 0
	var hits_21 := 0
	var hits_17 := 0
	for i in sample_n:
		var it := _make_leg_weapon(sr, 1422, 1, "rate|%d" % i)  # W1422 圣锋（匕首，21 玛莎与 17 克洛什都能装）
		var k := XTianqiWeakAffix.try_drop(it, sr)
		if k != "":
			hits += 1
			if k == "w21":
				hits_21 += 1
			elif k == "w17":
				hits_17 += 1
	var pct := float(hits) / float(sample_n)
	print("T958_RATE sample=%d hits=%d rate=%.4f w21=%d w17=%d" % [sample_n, hits, pct, hits_21, hits_17])
	_check("drop_rate_near_30pct", pct >= 0.25 and pct <= 0.35 and hits_21 > 80 and hits_17 > 80,
		{"sample": sample_n, "hits": hits, "rate": pct, "w21": hits_21, "w17": hits_17})


func _test_abyss_merchant() -> void:
	# Map184（26层深渊）有 W8301 袭击者(匕首)、W8302 映罪剑(剑)、W8304 裂垒重炮(枪械) 等三阶不朽武器
	var s := _tq_state([21, 55, 1], "zhengdao", 958600)  # 玛莎(剑/匕首/杖/书)、橙(枪械)、孙悟空/强者1
	s.actor(55).level = 1  # 低级弱者也能在珍藏里指定
	s.map_id = 184
	XAbyssMerchant.on_map_setup(s, 0, 184)
	var cur = XAbyssMerchant.run(s)
	var who := XAbyssMerchant.identity(s, 0)
	cur.claimed = true
	cur.appeared = true
	cur.identity = who
	cur.pool = (XAbyssMerchant.route(184).get("pool", []) as Array).duplicate(true)
	XAbyssMerchant.ledger(s).balances[XAbyssMerchant.ledger_key(str(who.key))] = 300
	var choices_w := XTianqiMerchant.collection_choices(s, "武器")
	var choices_a := XTianqiMerchant.collection_choices(s, "防具")
	var has_w21 := choices_w.any(func(c): return str(c.key) == "weak:w21" and int(c.cost) == 60 and str(c.name) == "专属·御风术（玛莎）" and str(c.get("card_title", "")) == "专属·御风术" and str(c.get("owner", "")) == "玛莎")
	var has_w55 := choices_w.any(func(c): return str(c.key) == "weak:w55" and int(c.cost) == 60 and str(c.name) == "专属·破伤风射线（橙）" and str(c.get("card_title", "")) == "专属·破伤风射线" and str(c.get("owner", "")) == "橙")
	var armor_no_weak := not choices_a.any(func(c): return bool(c.get("weak", false)))
	var w21_body := XTianqiWeakCard.body_text("w21", s)
	var body_no_dup := w21_body != "" and not w21_body.contains("专属·御风术") and not w21_body.contains("仅玛莎生效")
	_check("merchant_collection_lists_party_weak_at_60", has_w21 and has_w55 and armor_no_weak and body_no_dup,
		{"has_w21": has_w21, "has_w55": has_w55, "armor_no_weak": armor_no_weak, "body": w21_body})
	# 指定橙的专属（60点）：拿到枪械（橙能装）、带 w55、扣 60 点、总槽 6 且无普通传说词条
	var bal0 := XAbyssMerchant.balance(s, str(who.key))
	var got = XTianqiMerchant.draw(s, "collection", "武器", "weak:w55")
	_check("merchant_draw_weak_w55", got is Dictionary \
		and XTianqiWeakAffix.item_key(got) == "w55" \
		and XTianqiWeakAffix.actor_can_wear_weapon(s.actor(55), got) \
		and XAbyssMerchant.balance(s, str(who.key)) == bal0 - 60 \
		and (got.tianqi_affixes as Array).size() == 5 and _leg_count(got) == 0,
		{"got_type": typeof(got), "key": XTianqiWeakAffix.item_key(got) if got is Dictionary else got, "bal_diff": bal0 - XAbyssMerchant.balance(s, str(who.key))})
	# 指定普通传说（60点）：必出该普通传说，绝不附带弱者专属
	var plain_leg := ""
	for c in choices_w:
		if not bool(c.get("weak", false)) and not bool(c.get("rare", false)):
			plain_leg = str(c.key)
			break
	var got_plain = XTianqiMerchant.draw(s, "collection", "武器", plain_leg)
	_check("merchant_draw_plain_legendary_no_weak", got_plain is Dictionary \
		and XTianqiWeakAffix.item_key(got_plain) == "" \
		and (got_plain.tianqi_affixes as Array).any(func(a): return str(a.key) == plain_leg))
	# 指定不在队的弱者：拒绝
	var bad = XTianqiMerchant.draw(s, "collection", "武器", "weak:w26")
	_check("merchant_rejects_not_in_party_weak", bad is String, bad)


func _test_protection_entries() -> void:
	var s := _tq_state([21, 76], "zhengdao", 958700)
	s.gold = 999999999
	s.set_variable(20, 31)
	s.gain_item(2530, 500)
	s.gain_item(3411, 100)
	s.gain_item(XAlienation.stone_id(), 50)
	# 构造带 w21 专属的不朽法杖 + 不带专属的不朽法杖（供反证）
	var exc_w := _make_leg_weapon(s, 1416, 1, "prot|exc")
	XTianqiWeakAffix.ensure_exclusive(exc_w, "w21")
	s.gear.append(exc_w)
	var plain_w := _make_leg_weapon(s, 1416, 1, "prot|plain")
	s.gear.append(plain_w)
	# 1) 重铸（单条 + 锁条）：洗不出专属，也洗不掉专属
	var rf_ok := true
	var rf_err := {}
	for i in 10:
		var r1 := XTianqiReforge.reforge(s, plain_w, 0)
		if r1.has("error") or XTianqiWeakAffix.item_key(plain_w) != "":
			rf_ok = false
			rf_err = {"step": "plain", "i": i, "r": r1, "gold": s.gold}
		var r2 := XTianqiReforge.reforge(s, exc_w, 0)
		if r2.has("error") or XTianqiWeakAffix.item_key(exc_w) != "w21":
			rf_ok = false
			rf_err = {"step": "exc", "i": i, "r": r2, "gold": s.gold}
	var rl := XTianqiReforge.reforge_locked(s, exc_w, 0)
	_check("reforge_and_lock_protect", rf_ok and rl.has("ok") and XTianqiWeakAffix.item_key(exc_w) == "w21" and XTianqiWeakAffix.item_key(plain_w) == "",
		{"rf_ok": rf_ok, "rf_err": rf_err, "rl": rl})

	# 2) 武器词条吸取（转移）：材料上的专属吸不走，带专属的不朽武器不能再吸普通传说词条，吸普通词条后专属还在
	var leg_mat := _make_leg_weapon(s, 1416, 1, "prot|legmat")
	s.gear.append(leg_mat)
	var leg_idx := XTianqiWeakAffix.legendary_slot_index(leg_mat)
	var err_leg := XTianqiWeaponAbsorb.error_of(s, exc_w, 0, leg_mat, leg_idx)
	_check("absorb_blocks_second_legendary_on_immortal_exc", err_leg != "", err_leg)
	# 把 exc_w 当材料：entries(exc_w) 里不包含专属，吸到 plain_w 不会转移出专属（找一条 plain_w 没有的词条）
	var mat_idx := -1
	for mi in (exc_w.tianqi_affixes as Array).size():
		if XTianqiWeaponAbsorb.error_of(s, plain_w, 1, exc_w, mi) == "":
			mat_idx = mi
			break
	var abs_from_exc := XTianqiWeaponAbsorb.absorb(s, plain_w, 1, exc_w, mat_idx) if mat_idx >= 0 else {"error": "no_diff_affix"}
	_check("absorb_cannot_transfer_exclusive", abs_from_exc.has("ok") and XTianqiWeakAffix.item_key(plain_w) == "", abs_from_exc)
	# 再建一把带专属的武器当目标，吸普通基础条后专属还在
	var exc_w2 := _make_leg_weapon(s, 1416, 1, "prot|exc2")
	XTianqiWeakAffix.ensure_exclusive(exc_w2, "w21")
	s.gear.append(exc_w2)
	var base_mat := _make_leg_weapon(s, 1416, 0, "prot|basemat")
	# 给 base_mat 放一条 exc_w2 还没有的基础词条
	var bc := XTianqiAffixRoll.layer_candidates(base_mat, "base")
	var used_keys := (exc_w2.tianqi_affixes as Array).map(func(x): return str(x.key))
	var fresh_base := ""
	for bk in bc:
		if not used_keys.has(str(bk)):
			fresh_base = str(bk)
			break
	if fresh_base != "":
		XTianqiAffixRoll.set_affixes(base_mat, [{"key": fresh_base, "tier": 3, "grade": "normal", "extra": {}}])
	s.gear.append(base_mat)
	var abs_keep := XTianqiWeaponAbsorb.absorb(s, exc_w2, 0, base_mat, 0)
	_check("absorb_keeps_target_exclusive", abs_keep.has("ok") and XTianqiWeakAffix.item_key(exc_w2) == "w21", abs_keep)

	# 3) 破印升阶（试锋胚 → 破印阶）：洗不出专属，若有专属则保留且不超槽
	var brk_plain := XTianqiBreaker.make("zhanfeng", XTianqiBreaker.TRIAL, s)
	s.register_gear(brk_plain, "prot|brk_p")
	s.gear.append(brk_plain)
	var up_p := XTianqiBreaker.upgrade(s, brk_plain)
	_check("breaker_upgrade_no_exclusive", up_p.has("ok") and XTianqiWeakAffix.item_key(brk_plain) == "")

	# 4) 旧兵精铸（W1614 最后的牌 65 级不朽暗器 → 75 级不朽）：洗不出专属，已带专属则保留且槽数守恒（5+1=6）
	var ref_plain := _make_leg_weapon(s, 1614, 0, "prot|ref_p")
	s.gear.append(ref_plain)
	var rf_p := XTianqiBreaker.refine(s, ref_plain)
	var ref_exc := _make_leg_weapon(s, 1614, 1, "prot|ref_e")
	XTianqiWeakAffix.ensure_exclusive(ref_exc, "w76")
	s.gear.append(ref_exc)
	var rf_e := XTianqiBreaker.refine(s, ref_exc)
	_check("refine_keeps_exclusive_and_slot_cap", rf_p.has("ok") and XTianqiWeakAffix.item_key(ref_plain) == "" \
		and rf_e.has("ok") and XTianqiWeakAffix.item_key(ref_exc) == "w76" \
		and (ref_exc.tianqi_affixes as Array).size() == 5 and _leg_count(ref_exc) == 0,
		{"aff_n": (ref_exc.tianqi_affixes as Array).size(), "leg_n": _leg_count(ref_exc)})

	# 5) 异化刻印 / 重抽 / 净化：洗不出也洗不掉
	var al_att := XTianqiAlienGear.attach(s, exc_w2, "war", "qinran", "")
	var al_rr := XTianqiAlienGear.reroll(s, exc_w2)
	XAlienation.resolve(s, true)
	var al_pur := XTianqiAlienGear.purify(s, exc_w2)
	_check("alien_attach_reroll_purify_keeps_exclusive", not al_att.has("error") and al_rr.has("ok") and al_pur.has("ok") and XTianqiWeakAffix.item_key(exc_w2) == "w21")

	# 6) 锁定 / 出售 / 分解
	var safe_before := XSafeSell.reason(s, exc_w2)
	var can_manual_before := XItemMarks.can_sell(exc_w2) and not XItemMarks.is_locked(s, exc_w2)
	XItemMarks.toggle_lock(s, exc_w2)
	var locked_reforge := XTianqiReforge.reforge(s, exc_w2, 0)
	var locked_sell := XItemMarks.is_locked(s, exc_w2) and XSafeSell.reason(s, exc_w2) == "锁定"
	var locked_take := XGearSpend.take(s, [exc_w2])
	XItemMarks.toggle_lock(s, exc_w2)
	var unlocked_sell_ok := XItemMarks.can_sell(exc_w2) and not XItemMarks.is_locked(s, exc_w2) and XTianqiWeakAffix.item_key(exc_w2) == "w21"
	var al_dism_target := _make_leg_weapon(s, 1416, 1, "prot|dism")
	XTianqiWeakAffix.ensure_exclusive(al_dism_target, "w21")
	s.gear.append(al_dism_target)
	XTianqiAlienGear.attach(s, al_dism_target, "war", "qinran", "")
	XItemMarks.toggle_lock(s, al_dism_target)
	var dism_locked := XTianqiAlienGear.dismantle(s, al_dism_target)
	XItemMarks.toggle_lock(s, al_dism_target)
	var dism_open := XTianqiAlienGear.dismantle(s, al_dism_target)
	_check("lock_sell_dismantle_ok", safe_before == "专属词条" and can_manual_before \
		and locked_reforge.has("error") and locked_sell and not locked_take \
		and unlocked_sell_ok and dism_locked.has("error") and dism_open.has("ok"),
		{"safe": safe_before, "manual": can_manual_before, "l_rf": locked_reforge, "l_sell": locked_sell, "l_take": locked_take, "u_sell": unlocked_sell_ok, "dl": dism_locked, "do": dism_open})


func _test_ui_visibility() -> void:
	var s := _tq_state([21, 14], "zhengdao", 958800)  # 玛莎(21)、关羽(14，都能装剑 W1415)
	s.set_variable(20, 31)
	var a21: XActor = s.actor(21)
	var a14: XActor = s.actor(14)
	a21._lv = 80
	a14._lv = 80
	var sw := _make_leg_weapon(s, 1415, 1, "ui|sw")
	XTianqiWeakAffix.ensure_exclusive(sw, "w21")
	s.gear.append(sw)
	var plain := _make_leg_weapon(s, 1415, 0, "ui|plain")
	s.gear.append(plain)
	# 1) 掉落提示：XDropFx 分档 >= 2、副标题带专属名与归属；结算页 grouped_drops 保留 weak_key
	var fx_tier := XDropFx.classify(sw, s, {"source": "battle_victory"})
	var fx_sub := XDropFx.item_subtitle(fx_tier, sw)
	var gdrops := XVictoryScreen.grouped_drops([{"kind": 2, "id": 1415, "weak_key": "w21"}, {"kind": 2, "id": 1415}])
	_check("drop_notice_shows_weak", fx_tier >= 2 and fx_sub.contains("专属·御风术") and fx_sub.contains("玛莎") \
		and gdrops.size() == 2 and gdrops.any(func(d): return str(d.get("weak_key", "")) == "w21") \
		and XTianqiWeakCard.short_tag_of_key("w21", s) == "专属·御风术（玛莎）", {"tier": fx_tier, "sub": fx_sub})

	# 2) 装备卡（背包未穿戴、本人装上亮、别人装上灰）
	var card_bag := XSkinItemPage.card_data(sw, false, null)
	var card_own := XSkinItemPage.card_data(sw, false, a21)
	var card_oth := XSkinItemPage.card_data(sw, false, a14)
	var get_weak_rows := func(cd: Dictionary) -> Array:
		for sec in cd.get("sections", []):
			if str(sec.get("tag", "")) == "gear_kv":
				return (sec.get("kv_rows", []) as Array).filter(func(r): return str(r.get("head", "")) == "专属")
		return []
	var wr_bag: Array = get_weak_rows.call(card_bag)
	var wr_own: Array = get_weak_rows.call(card_own)
	var wr_oth: Array = get_weak_rows.call(card_oth)
	_check("gear_card_bright_for_owner_and_bag", not wr_bag.is_empty() and not wr_own.is_empty() \
		and wr_own[0].color == XUiSkin.GOLD_LIGHT and str(wr_own[0].text).contains("御风术") and str(wr_own[0].text).contains("仅玛莎生效") \
		and wr_bag[0].color == XUiSkin.GOLD_LIGHT, wr_own)
	_check("gear_card_gray_for_other", not wr_oth.is_empty() \
		and wr_oth.all(func(r): return r.color == XTianqiWeakCard.GREY) \
		and str(wr_oth[0].text).contains("仅玛莎生效"), wr_oth)

	# 3) 换装对比（本人亮、别人灰、写明归谁）
	var cmp_own := XTianqiWeakCard.compare_rows(plain, sw, a21, s)
	var cmp_oth := XTianqiWeakCard.compare_rows(plain, sw, a14, s)
	var cmp_rm := XTianqiWeakCard.compare_rows(sw, plain, a21, s)
	_check("equip_compare_owner_bright_other_gray", cmp_own.size() == 1 and cmp_own[0].color == XUiSkin.GOLD_LIGHT \
		and str(cmp_own[0].text).contains("仅玛莎生效") \
		and cmp_oth.size() == 1 and cmp_oth[0].color == XTianqiWeakCard.GREY \
		and cmp_rm.size() == 1 and cmp_rm[0].color == XUiSkin.DOWN, {"own": cmp_own, "oth": cmp_oth, "rm": cmp_rm})

	# 4) 背包/商店/仓库/装备候选/工坊列表：名称后独立「专属」小标，右列纯数量与无专属行对齐
	var tags_sw := XTianqiAffixText.item_summary_tags(sw)
	var tags_pl := XTianqiAffixText.item_summary_tags(plain)
	var bag_scene := XItemScene.new()
	var bag_page := XSkinItemPage.new(bag_scene)
	var row_sw := bag_page._row(sw, "1/9,999", false)
	var row_pl := bag_page._row(plain, "1/9,999", false)
	bag_page.free()
	bag_scene.free()
	var shop_scene := XShop.new()
	var shop_page := XSkinShopPage.new(shop_scene)
	var shop_sw := shop_page.sell_row({"rec": sw, "count": 1, "kind": 2, "id": 1415}, true)
	var shop_pl := shop_page.sell_row({"rec": plain, "count": 1, "kind": 2, "id": 1415}, true)
	shop_page.free()
	shop_scene.free()
	var ws_sw := XAlienWorkshop._gear_label(sw)
	var ws_pl := XAlienWorkshop._gear_label(plain)
	_check("list_badge_exclusive_separated_from_count", tags_sw.has("专属") and not tags_pl.has("专属") \
		and XSkinTag.color_for("专属") == XUiSkin.GOLD \
		and (row_sw.get("tags", []) as Array).has("专属") and str(row_sw.right) == "1/9,999" \
		and not (row_pl.get("tags", []) as Array).has("专属") and str(row_pl.right) == "1/9,999" \
		and (shop_sw.get("tags", []) as Array).has("专属") and not (shop_pl.get("tags", []) as Array).has("专属") \
		and ws_sw.contains("专属") and not ws_pl.contains("专属"),
		{"row_sw": row_sw, "shop_sw": shop_sw, "ws_sw": ws_sw, "ws_pl": ws_pl})


func _test_full_playthrough_and_save() -> void:
	# 真走一遍：打赢 → 掉出 → 背包看到 → 装上 → 战斗里生效 → 存读档 / 换档 / 战败重来还在、不串档
	var s := _tq_state([21], "zhengdao", 958900)
	s.set_variable(20, 31)
	var a21: XActor = s.actor(21)
	a21._lv = 80
	for sid in [4507, 10707]:
		if not a21.skill_ids.has(sid):
			a21.skill_ids.append(sid)
	# 用真实战斗结算发放武器 W1416（三阶不朽法杖，玛莎能装）直到掉出 w21 专属
	var dropped_item := {}
	var victory_had_tag := false
	for attempt in 60:
		var lg := XBattleLogic.new()
		lg.setup(1, s)
		for e in lg.enemies:
			e.hp = 0
		var r := {"exp": 100, "gold": 100, "drops": [{"kind": 2, "id": 1416, "src": "play|%d" % attempt}]}
		var before_n := s.gear.size()
		lg.grant(r)
		lg.end_battle(0)
		if s.gear.size() > before_n and XTianqiWeakAffix.item_key(s.gear[-1]) == "w21":
			dropped_item = s.gear[-1]
			victory_had_tag = str(r.drops[0].get("weak_key", "")) == "w21"
			break
	_check("e2e_battle_win_drops_exclusive", not dropped_item.is_empty() and victory_had_tag)
	if dropped_item.is_empty():
		return
	# 背包看到 → 装上
	_check("e2e_in_bag_visible", s.gear.any(func(g): return is_same(g, dropped_item)) and XTianqiWeakCard.short_tag(dropped_item, s) == "专属·御风术（玛莎）")
	a21.equips[0] = dropped_item
	s.lose_gear(dropped_item, false)
	a21.refresh_passive()
	# 进战斗验证专属生效（玛莎 w21 御风术：技能 4507 风旋术改按敏捷计算、proj_of 非空）
	a21.recover_all()
	var lg2 := XBattleLogic.new()
	lg2.setup(1, s)
	var act_keys2 := XTianqiWeakAffix.active_keys(lg2, a21)
	var proj2 := XTianqiWeakAffix.proj_of(a21, 4507, s)
	var eff_on := act_keys2.has("w21") and not proj2.is_empty()
	# 模拟战败重来（result = 2）：专属武器和词条仍在
	lg2.end_battle(2)
	_check("e2e_battle_active_and_defeat_keeps", eff_on and XTianqiWeakAffix.item_key(a21.equips[0]) == "w21",
		{"act_keys": act_keys2, "proj": proj2, "eq0": XTianqiWeakAffix.item_key(a21.equips[0]), "hp": a21.hp, "in_lg": lg2.actors.has(a21)})
	# 存档 → 换档（开一份不含专属的另档）→ 读档回来：还在、不串档、仍生效
	var saved_dict := s.to_dict()
	var saved_json := JSON.stringify(saved_dict)
	var other_s := _tq_state([14], "zhengdao", 958901)
	_check("e2e_other_save_no_leak", not other_s.gear.any(func(g): return XTianqiWeakAffix.item_key(g) == "w21") \
		and XTianqiWeakAffix.item_key(other_s.actor(14).equips[0]) == "")
	var parsed = JSON.parse_string(saved_json)
	var loaded := XState.from_dict(parsed)
	XState.current = loaded
	var a21_l: XActor = loaded.actor(21)
	var lg3 := XBattleLogic.new()
	lg3.setup(1, loaded)
	var act_keys3 := XTianqiWeakAffix.active_keys(lg3, a21_l)
	var proj3 := XTianqiWeakAffix.proj_of(a21_l, 4507, loaded)
	var eff_after_load := XTianqiWeakAffix.item_key(a21_l.equips[0]) == "w21" \
		and act_keys3.has("w21") and not proj3.is_empty()
	lg3.end_battle(0)
	_check("e2e_save_load_keeps_and_works", eff_after_load,
		{"eq0": XTianqiWeakAffix.item_key(a21_l.equips[0]), "act_keys": act_keys3, "proj": proj3})


func _test_cheng_immortal_gun() -> void:
	# 协调交代另查：橙（55）装不朽枪械（W1859 三沐三熏）挂 w55 破伤风射线，不靠水果武器能否完整生效
	var s := _tq_state([55], "zhengdao", 958950)
	s.set_variable(20, 31)
	var a55: XActor = s.actor(55)
	a55._lv = 80
	for sid in [2076, 2078, 2082]:
		if not a55.skill_ids.has(sid):
			a55.skill_ids.append(sid)
	var gun := _make_leg_weapon(s, 1859, 1, "cheng|gun")
	XTianqiWeakAffix.ensure_exclusive(gun, "w55")
	a55.equips[0] = gun
	a55.refresh_passive()
	a55.recover_all()
	var lg := XBattleLogic.new()
	lg.setup(1, s)
	var act_before := XTianqiWeakAffix.active_keys(lg, a55)
	var e: XEnemy = lg.enemies[0]
	e.add_param(0, 500000000.0)
	e.param_refresh()
	e.hp = e.param(0)
	a55.mp = 99999
	a55.tp = 100
	# 1) 放坏死光线 2078（挂坏死 10806 → 留伤口标记；多放几次防 2078 命中或状态率浮动）
	var has_mark := false
	for _try in 5:
		e.hp = e.param(0)
		lg.act(a55, XDB.rec("Skills", 2078), e)
		if XTianqiWeakMarks.has(lg, a55, "w55", e):
			has_mark = true
			break
	# 2) 放重型歼敌弹 2076（自身炮火，非水果武器技 → 20% 伤害渗入伤口）
	e.hp = e.param(0)
	lg.act(a55, XDB.rec("Skills", 2076), e)
	var stored := float(XTianqiWeakAffix.stock(lg, a55, "w55").get("sum", {}).get(e, 0.0))
	# 3) 再放坏死光线 2078（引爆伤口）
	e.hp = e.param(0)
	var logs := lg.act(a55, XDB.rec("Skills", 2078), e)
	var burst := logs.any(func(x): return x is Dictionary and str(x.get("text", "")).contains("破伤风射线"))
	lg.end_battle(0)
	_check("cheng_w55_works_with_immortal_gun_without_fruit", has_mark and stored > 0.0 and burst,
		{"mark": has_mark, "stored": stored, "burst": burst, "active": act_before, "states": e.state_ids, "eq0": XTianqiWeakAffix.item_key(a55.equips[0])})


func _test_xiyou_zero_diff() -> void:
	# 西游档同种子零差异（DROP_ENABLED 开 vs 关）
	var run_xiyou := func(drop_on: bool) -> String:
		XTianqiWeakAffix.DROP_ENABLED = drop_on
		seed(958999)
		var s := XState.new()
		s.orb_seed = 958999
		s.random_master = XRandomStream.hex64(958999)
		s.difficulty = 3
		s.party = [21]
		s.battle_slots = [21, 0, 0, 0, 0]
		s.actor(21).level = 80
		XState.current = s
		XTextFix.sync_mode()
		for i in 15:
			s.gain_gear("weapon", 1416, 1)
		return JSON.stringify(s.gear, "", true)
	var j_off: String = run_xiyou.call(false)
	var j_on: String = run_xiyou.call(true)
	XTianqiWeakAffix.DROP_ENABLED = true
	_check("xiyou_same_seed_zero_diff", j_off == j_on and not j_on.contains("tianqi_exclusive"))


func _finish() -> void:
	var passed := 0
	var failed := []
	for r in results:
		if r.passed:
			passed += 1
		else:
			failed.append(r)
			print("FAIL %s: %s" % [r.name, str(r.detail)])
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit(0 if failed.is_empty() else 1)
