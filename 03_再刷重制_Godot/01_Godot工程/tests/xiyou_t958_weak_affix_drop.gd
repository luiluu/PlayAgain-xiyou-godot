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
	_test_p1_rng_isolation_full()
	_test_all_weak_actors_and_rate()
	_test_guardian_first_pity()
	_test_abyss_merchant()
	_test_protection_entries()
	_test_p2_auto_spend_and_legendary_guard()
	_test_ui_visibility()
	_test_p3_messages_and_cards()
	_test_full_playthrough_and_save()
	_test_real_kill_save_reload_flow()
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
	# 强者不进候选；w48（莉娜）于 T910 正式启用应进候选，临时关 enabled=false 时则排除
	var s_mix := _tq_state([1, 48, 2, 22], "zhengdao", 958102)
	var sword_tpl := XGear.template("weapon", 1415)
	var cand_on := XTianqiWeakAffix.drop_candidates(sword_tpl, s_mix)
	var w48_raw: Dictionary = XTianqiWeakAffix.data().get("entries", {}).get("w48", {})
	XTianqiWeakAffix.test_entries["w48"] = w48_raw.duplicate(true)
	XTianqiWeakAffix.test_entries["w48"]["enabled"] = false
	var cand_off := XTianqiWeakAffix.drop_candidates(sword_tpl, s_mix)
	XTianqiWeakAffix.test_entries.erase("w48")
	_check("strong_and_disabled_w48_excluded", cand_on == ["w48"] and cand_off.is_empty(), {"on": cand_on, "off": cand_off})
	# 没掷出传说词条的武器（D548 放宽到传说及以上）同样可进判定，且绝不推进 tq_rng_n
	var no_leg := _make_leg_weapon(s, 1415, 0, "test|noleg")
	var rng_n_before := int(no_leg.get("tq_rng_n", 0))
	XTianqiWeakAffix.try_drop(no_leg, s)
	_check("no_legendary_still_eligible_and_zero_rng_drift", int(no_leg.get("tq_rng_n", 0)) == rng_n_before)
	# 史诗及以下武器（grade < 4）不出专属；传说武器（如试锋胚，quality == chuanshuo）可出专属且总槽守恒（4普通+1专属=5）
	var epic_wid := 0
	for r in XDB.table("Weapons"):
		if r is Dictionary and str(r.get("name", "")) != "":
			var tpl := XGear.template("weapon", int(r.id))
			if not tpl.is_empty() and XQuality.grade(tpl) == 3 and XTianqiWeakAffix.actor_can_wear_weapon(s.actor(21), tpl):
				epic_wid = int(r.id)
				break
	var epic_ok := false
	if epic_wid > 0:
		var ew := XGear.create("weapon", epic_wid, s)
		s.register_gear(ew, "test|epic")
		epic_ok = not XTianqiWeakAffix.drop_eligible(ew, s) and XTianqiWeakAffix.try_drop(ew, s) == ""
	_check("epic_below_legendary_blocked", epic_ok, epic_wid)
	# 传说试锋胚（65 级传说）可掉出专属，且命中后保留 4 条普通/特效＋1 专属＝5 槽
	var trial_hit := {}
	for i in 120:
		var tw := XTianqiBreaker.make("zhanfeng", XTianqiBreaker.TRIAL, s)
		s.register_gear(tw, "test|trial|%d" % i)
		if XTianqiWeakAffix.try_drop(tw, s) != "":
			trial_hit = tw
			break
	_check("chuanshuo_trial_drops_exclusive_and_slot_cap", not trial_hit.is_empty() \
		and XTianqiAffixRoll.quality_key(trial_hit) == "chuanshuo" \
		and (trial_hit.get("tianqi_affixes", []) as Array).size() == 4 \
		and int(trial_hit.get("tq_rng_n", 0)) == 0,
		{"aff_n": (trial_hit.get("tianqi_affixes", []) as Array).size(), "key": XTianqiWeakAffix.item_key(trial_hit)})
	# 寻常难度（D548）同样能掉出专属
	var s_xc := _tq_state([21, 55, 26], "xunchang", 958103)
	var xc_exc := 0
	for i in 100:
		s_xc.gain_gear("weapon", 1416, 1, "xc|%d" % i)
		if XTianqiWeakAffix.item_key(s_xc.gear[-1]) != "":
			xc_exc += 1
	_check("xunchang_can_drop_exclusive", xc_exc > 0, xc_exc)
	# 专属表角色唯一校验（一人只能有一条）
	var seen_actors := {}
	var dup_actors := []
	var all_entries: Dictionary = XTianqiWeakAffix.data().get("entries", {})
	for k in all_entries:
		var aid := int(all_entries[k].get("actor", 0))
		if seen_actors.has(aid):
			dup_actors.append(aid)
		seen_actors[aid] = k
	_check("table_one_entry_per_actor", dup_actors.is_empty() and seen_actors.size() == all_entries.size(), dup_actors)

	# 2) 占传说词条那一格：不朽（6槽：5+1）与神话双传说（7槽：6+1，仍留 1 条传说）
	var hit_immortal := {}
	for i in 120:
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
	for i in 120:
		var it := _make_leg_weapon(s, 2002, 2, "myth|%d" % i)  # 80 级神话剑（玛莎可装）
		var k := XTianqiWeakAffix.try_drop(it, s)
		if k != "":
			hit_mythic = it
			break
	_check("mythic_double_legendary_replaces_only_one", not hit_mythic.is_empty() \
		and XTianqiWeakAffix.item_key(hit_mythic) in ["w21", "w17"] \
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

	# 4) 读档不变
	var s_r1 := _tq_state([21], "zhengdao", 958300)
	var s_r2 := _tq_state([21], "zhengdao", 958300)
	for i in 20:
		s_r1.gain_gear("weapon", 1416, 1, "reload|%d" % i)
		s_r2.gain_gear("weapon", 1416, 1, "reload|%d" % i)
	_check("reload_same_drops_exact", JSON.stringify(s_r1.gear, "", true) == JSON.stringify(s_r2.gear, "", true))


func _test_p1_rng_isolation_full() -> void:
	# P1-1 强回归：同源 40 把高迪恩（玛莎、证道、种子 958301）开 vs 关 DROP_ENABLED，
	# 命中与未命中两种均比对：tq_rng_n 计数、首次重铸、旧兵精铸、异化重抽、下一件掉落、读档重打
	XTianqiWeakAffix.DROP_ENABLED = false
	var s_off := _tq_state([21, 76], "zhengdao", 958301)
	s_off.gold = 999999999
	s_off.set_variable(20, 31)
	s_off.gain_item(2530, 500)
	s_off.gain_item(XAlienation.stone_id(), 100)
	for i in 40:
		s_off.gain_gear("weapon", 1416, 1, "iso|%d" % i)
	s_off.gain_gear("weapon", 1434, 1, "iso|next")

	XTianqiWeakAffix.DROP_ENABLED = true
	var s_on := _tq_state([21, 76], "zhengdao", 958301)
	s_on.gold = 999999999
	s_on.set_variable(20, 31)
	s_on.gain_item(2530, 500)
	s_on.gain_item(XAlienation.stone_id(), 100)
	for i in 40:
		s_on.gain_gear("weapon", 1416, 1, "iso|%d" % i)
	s_on.gain_gear("weapon", 1434, 1, "iso|next")

	var hit_idx := []
	var miss_idx := []
	var rng_n_all_zero := true
	var miss_pre_exact := true
	for i in 40:
		var g_on: Dictionary = s_on.gear[i]
		var g_off: Dictionary = s_off.gear[i]
		if int(g_on.get("tq_rng_n", 0)) != 0 or int(g_off.get("tq_rng_n", 0)) != 0:
			rng_n_all_zero = false
		if XTianqiWeakAffix.item_key(g_on) != "":
			hit_idx.append(i)
		else:
			miss_idx.append(i)
			if JSON.stringify(g_on, "", true) != JSON.stringify(g_off, "", true):
				miss_pre_exact = false
	var next_drop_exact := JSON.stringify(s_on.gear[40], "", true) == JSON.stringify(s_off.gear[40], "", true)
	# 首次重铸对照：未命中组全部 100% 逐字一致；命中组重铸第 0 条后 tq_rng_n 均为 1 且新词条一致（当该条层相同时）
	var miss_reforge_exact := true
	for i in miss_idx:
		var r_on := XTianqiReforge.reforge(s_on, s_on.gear[i], 0)
		var r_off := XTianqiReforge.reforge(s_off, s_off.gear[i], 0)
		if r_on.has("error") or r_off.has("error") or JSON.stringify(s_on.gear[i], "", true) != JSON.stringify(s_off.gear[i], "", true):
			miss_reforge_exact = false
			break
	var hit_reforge_rng_exact := not hit_idx.is_empty()
	for i in hit_idx:
		var g_on: Dictionary = s_on.gear[i]
		var g_off: Dictionary = s_off.gear[i]
		var r_on := XTianqiReforge.reforge(s_on, g_on, 0)
		var r_off := XTianqiReforge.reforge(s_off, g_off, 0)
		if r_on.has("error") or r_off.has("error") or int(g_on.get("tq_rng_n", -1)) != int(g_off.get("tq_rng_n", -2)):
			hit_reforge_rng_exact = false
			break
	# 异化重抽对照（命中件与未命中件均验）：attach 固定词条后 reroll，开/关产物与 tq_rng_n 完全一致
	var alien_reroll_exact := not hit_idx.is_empty() and not miss_idx.is_empty()
	for idx in [miss_idx[0], hit_idx[0]]:
		var g_on: Dictionary = s_on.gear[idx]
		var g_off: Dictionary = s_off.gear[idx]
		XTianqiAlienGear.attach(s_on, g_on, "war", "qinran", "")
		XTianqiAlienGear.attach(s_off, g_off, "war", "qinran", "")
		var ar_on := XTianqiAlienGear.reroll(s_on, g_on)
		var ar_off := XTianqiAlienGear.reroll(s_off, g_off)
		XAlienation.resolve(s_on, true)
		XAlienation.resolve(s_off, true)
		if ar_on.has("error") or ar_off.has("error") \
			or str(g_on.get("alien", {}).get("affix", "")) != str(g_off.get("alien", {}).get("affix", "")) \
			or int(g_on.get("tq_rng_n", -1)) != int(g_off.get("tq_rng_n", -2)):
			alien_reroll_exact = false
			break
	# 旧兵精铸对照（W1614 最后的牌，白晶晶 76 能装）：找到命中件与未命中件各 1 件，精铸后未命中逐字一致，命中计数一致且保留专属
	XTianqiWeakAffix.DROP_ENABLED = false
	var sr_off := _tq_state([76], "zhengdao", 958305)
	sr_off.gold = 999999999
	sr_off.set_variable(20, 31)
	sr_off.gain_item(2530, 500)
	sr_off.gain_item(3411, 100)
	for i in 40:
		sr_off.gain_gear("weapon", 1614, 1, "ref|%d" % i)
	XTianqiWeakAffix.DROP_ENABLED = true
	var sr_on := _tq_state([76], "zhengdao", 958305)
	sr_on.gold = 999999999
	sr_on.set_variable(20, 31)
	sr_on.gain_item(2530, 500)
	sr_on.gain_item(3411, 100)
	for i in 40:
		sr_on.gain_gear("weapon", 1614, 1, "ref|%d" % i)
	var ref_miss := -1
	var ref_hit := -1
	for i in 40:
		if XTianqiWeakAffix.item_key(sr_on.gear[i]) == "" and ref_miss < 0:
			ref_miss = i
		elif XTianqiWeakAffix.item_key(sr_on.gear[i]) != "" and ref_hit < 0:
			ref_hit = i
	var refine_exact := ref_miss >= 0 and ref_hit >= 0
	if refine_exact:
		var rf_on_m := XTianqiBreaker.refine(sr_on, sr_on.gear[ref_miss])
		var rf_off_m := XTianqiBreaker.refine(sr_off, sr_off.gear[ref_miss])
		if rf_on_m.has("error") or rf_off_m.has("error") or JSON.stringify(sr_on.gear[ref_miss], "", true) != JSON.stringify(sr_off.gear[ref_miss], "", true):
			refine_exact = false
		var rf_on_h := XTianqiBreaker.refine(sr_on, sr_on.gear[ref_hit])
		var rf_off_h := XTianqiBreaker.refine(sr_off, sr_off.gear[ref_hit])
		if rf_on_h.has("error") or rf_off_h.has("error") or int(sr_on.gear[ref_hit].get("tq_rng_n", -1)) != int(sr_off.gear[ref_hit].get("tq_rng_n", -2)) \
			or XTianqiWeakAffix.item_key(sr_on.gear[ref_hit]) != "w76":
			refine_exact = false
	_check("p1_rng_isolation_hit_and_miss_zero_drift", not hit_idx.is_empty() and not miss_idx.is_empty() \
		and rng_n_all_zero and miss_pre_exact and next_drop_exact and miss_reforge_exact \
		and hit_reforge_rng_exact and alien_reroll_exact and refine_exact,
		{"hits": hit_idx.size(), "miss": miss_idx.size(), "n0": rng_n_all_zero, "pre": miss_pre_exact,
		"next": next_drop_exact, "mrf": miss_reforge_exact, "hrf": hit_reforge_rng_exact,
		"alien": alien_reroll_exact, "refine": refine_exact})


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

	# 2) 验证 w48 莉娜尊重 enabled 开关：临时关掉时 0 命中，恢复默认开启（T910 已启用）正常掉落
	var s48 := _tq_state([48], "zhengdao", 958499)
	XTianqiWeakAffix.test_entries["w48"] = (entries["w48"] as Dictionary).duplicate(true)
	XTianqiWeakAffix.test_entries["w48"]["enabled"] = false
	var w48_off_hits := 0
	for i in 60:
		var it := _make_leg_weapon(s48, 1416, 1, "w48off|%d" % i)
		if XTianqiWeakAffix.try_drop(it, s48) != "":
			w48_off_hits += 1
	XTianqiWeakAffix.test_entries.erase("w48")
	var w48_on_hit := false
	for i in 100:
		var it := _make_leg_weapon(s48, 1416, 1, "w48on|%d" % i)
		if XTianqiWeakAffix.try_drop(it, s48) == "w48":
			w48_on_hit = true
			break
	_check("w48_respects_enabled_flag", w48_off_hits == 0 and w48_on_hit, {"off_hits": w48_off_hits, "on_hit": w48_on_hit})

	# 3) 实测几率落在表内 drop_rate（10.5%）附近（1000 件合格武器样本）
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
	var want_rate := float(XTianqiWeakAffix.rules().get("drop_rate", 0.105))
	print("T958_RATE sample=%d hits=%d rate=%.4f want=%.4f w21=%d w17=%d" % [sample_n, hits, pct, want_rate, hits_21, hits_17])
	_check("drop_rate_near_table_rate", pct >= want_rate - 0.03 and pct <= want_rate + 0.03 and hits_21 > 25 and hits_17 > 25,
		{"sample": sample_n, "hits": hits, "rate": pct, "want": want_rate, "w21": hits_21, "w17": hits_17})


func _guardian_troop(fl: int) -> int:
	for tid in XZhenqi.GUARDIANS:
		if int(XZhenqi.GUARDIANS[tid]) == fl:
			return int(tid)
	return 0


func _test_guardian_first_pity() -> void:
	var t12 := _guardian_troop(12)
	var t13 := _guardian_troop(13)
	var t14 := _guardian_troop(14)
	_check("guardian_troops_found", t12 > 0 and t13 > 0 and t14 > 0, [t12, t13, t14])
	# 1) 12 层首杀必得（含寻常难度、花木兰必得能变招的 6 类武器之一）、重打不给、读档不重复
	var s1 := _tq_state([69, 1, 13], "xunchang", 958510)  # 花木兰(69)＋强者，寻常难度
	s1.set_variable(20, 12)
	s1.map_id = 0
	var sv1 := XSave.save(1)
	var lg1 := XBattleLogic.new()
	lg1.setup(t12, s1)
	for e in lg1.enemies:
		e.hp = 0
	var r1 := {"exp": 100, "gold": 100, "drops": []}
	lg1.grant(r1)
	lg1.end_battle(0)
	var pity_w := s1.gear.filter(func(g): return XTianqiWeakAffix.item_key(g) == "w69")
	var mulan_ok := sv1 and pity_w.size() == 1 \
		and XTianqiAffixRoll.quality_key(pity_w[0]) == "chuanshuo" \
		and XTianqiWeakAffix.actor_weapon_transforms(s1.actor(69), pity_w[0], "w69") \
		and (pity_w[0].get("tianqi_affixes", []) as Array).size() == 4
	_check("pity_f12_first_kill_gives_mulan_transform_legendary", mulan_ok,
		{"sv1": sv1, "n": pity_w.size(), "q": XTianqiAffixRoll.quality_key(pity_w[0]) if not pity_w.is_empty() else "", "wt": int(pity_w[0].get("wtypeId", 0)) if not pity_w.is_empty() else 0})
	# P3-3：保底武器只写胜利文字一次，不重复追加进 r.drops
	var vt_hits := lg1.victory_texts.filter(func(t): return str(t).contains("专属·木兰兵法（花木兰）")).size()
	_check("pity_p3_3_single_victory_notice", (r1.drops as Array).is_empty() and vt_hits == 1, {"drops": r1.drops, "vt": lg1.victory_texts})
	# 重打 12 层不给
	var before_re := s1.gear.size()
	var lg1b := XBattleLogic.new()
	lg1b.setup(t12, s1)
	for e in lg1b.enemies:
		e.hp = 0
	lg1b.grant({"exp": 100, "gold": 100, "drops": []})
	lg1b.end_battle(0)
	_check("pity_f12_repeat_no_give", s1.gear.size() == before_re)
	# 落盘战后档、读档回来再打 13 层也不重复给
	var sv2 := XSave.save(2)
	var ld2 := XSave.load_slot(2)
	var s1_after := XState.current
	s1_after.set_variable(20, 13)
	var before_reload_13 := s1_after.gear.size()
	var lg1c := XBattleLogic.new()
	lg1c.setup(t13, s1_after)
	for e in lg1c.enemies:
		e.hp = 0
	lg1c.grant({"exp": 100, "gold": 100, "drops": []})
	lg1c.end_battle(0)
	_check("pity_after_save_reload_no_duplicate", sv2 and ld2 and s1_after.gear.size() == before_reload_13)
	# 读回战前档 1 重打 12 层首杀：产出武器逐字一致
	var ld1 := XSave.load_slot(1)
	var s1_pre := XState.current
	var lg1d := XBattleLogic.new()
	lg1d.setup(t12, s1_pre)
	for e in lg1d.enemies:
		e.hp = 0
	lg1d.grant({"exp": 100, "gold": 100, "drops": []})
	lg1d.end_battle(0)
	var pity_w2 := s1_pre.gear.filter(func(g): return XTianqiWeakAffix.item_key(g) == "w69")
	_check("pity_reload_pre_battle_exact_match", ld1 and pity_w.size() == 1 and pity_w2.size() == 1 \
		and JSON.stringify(pity_w[0], "", true) == JSON.stringify(pity_w2[0], "", true))

	# 2) 已有专属不给
	var s2 := _tq_state([21, 1, 13], "jiusi", 958511)
	s2.set_variable(20, 12)
	var pre_exc := _make_leg_weapon(s2, 1415, 1, "already|exc")
	XTianqiWeakAffix.ensure_exclusive(pre_exc, "w21", s2)
	s2.gear.append(pre_exc)
	var lg2 := XBattleLogic.new()
	lg2.setup(t12, s2)
	for e in lg2.enemies:
		e.hp = 0
	var b2 := s2.gear.size()
	lg2.grant({"exp": 100, "gold": 100, "drops": []})
	lg2.end_battle(0)
	_check("pity_already_obtained_no_give", s2.gear.size() == b2)

	# 3) 12 层当时没弱者不给 → 后面带弱者首杀 13 层补给 → 首杀 14 层不再给（一档一次）
	var s3 := _tq_state([1, 13, 2], "jiusi", 958512)  # 全强者，无弱者
	s3.set_variable(20, 12)
	var lg3a := XBattleLogic.new()
	lg3a.setup(t12, s3)
	for e in lg3a.enemies:
		e.hp = 0
	var b3a := s3.gear.size()
	lg3a.grant({"exp": 100, "gold": 100, "drops": []})
	lg3a.end_battle(0)
	var no_weak_f12 := s3.gear.size() == b3a
	# 加入玛莎到助力位（第 5 格），重打 12 层仍不给，首杀 13 层补上，首杀 14 层不再给
	XTianqi._joining = true
	s3.add_actor(21)
	XTianqi._joining = false
	s3.battle_slots[4] = 21
	s3.rearrange_actors()
	var lg3b := XBattleLogic.new()
	lg3b.setup(t12, s3)
	for e in lg3b.enemies:
		e.hp = 0
	lg3b.grant({"exp": 100, "gold": 100, "drops": []})
	lg3b.end_battle(0)
	var f12_retry_still_no := s3.gear.size() == b3a
	s3.set_variable(20, 13)
	var lg3c := XBattleLogic.new()
	lg3c.setup(t13, s3)
	for e in lg3c.enemies:
		e.hp = 0
	lg3c.grant({"exp": 100, "gold": 100, "drops": []})
	lg3c.end_battle(0)
	var f13_makeup := s3.gear.filter(func(g): return XTianqiWeakAffix.item_key(g) == "w21").size() == 1
	s3.set_variable(20, 14)
	var b3d := s3.gear.size()
	var lg3d := XBattleLogic.new()
	lg3d.setup(t14, s3)
	for e in lg3d.enemies:
		e.hp = 0
	lg3d.grant({"exp": 100, "gold": 100, "drops": []})
	lg3d.end_battle(0)
	var f14_no_second := s3.gear.size() == b3d
	_check("pity_no_weak_at_f12_makeup_at_f13_once", no_weak_f12 and f12_retry_still_no and f13_makeup and f14_no_second,
		{"f12_no": no_weak_f12, "f12_re": f12_retry_still_no, "f13_mk": f13_makeup, "f14_no": f14_no_second})

	# 4) P3-2：试炼与无奖励战斗不发保底，且不占首杀记录
	var s4 := _tq_state([21, 1, 13], "jiusi", 958513)
	s4.set_variable(20, 12)
	var lg4 := XBattleLogic.new()
	lg4.setup(t12, s4)
	for e in lg4.enemies:
		e.zq_trial_loot = true
		e.hp = 0
	var b4 := s4.gear.size()
	var trial_ret := XTianqiWeakAffix.grant_guardian_first_pity(lg4, {"drops": []})
	lg4.end_battle(0)
	var trial_blocked := trial_ret.is_empty() and s4.gear.size() == b4 and not XTianqiWeakAffix.has_obtained(s4)
	# 同档真打一场正常 12 层首杀仍能拿到保底
	var lg4b := XBattleLogic.new()
	lg4b.setup(t12, s4)
	for e in lg4b.enemies:
		e.hp = 0
	lg4b.grant({"exp": 100, "gold": 100, "drops": []})
	lg4b.end_battle(0)
	_check("pity_p3_2_trial_blocked_and_real_still_gets", trial_blocked and s4.gear.filter(func(g): return XTianqiWeakAffix.item_key(g) == "w21").size() == 1,
		{"trial_blocked": trial_blocked, "after_n": s4.gear.size() - b4})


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


func _test_p2_auto_spend_and_legendary_guard() -> void:
	# 1) P2-1：未锁同底子两件「专属在前、普通在后」，自动扣 1 件先扣普通件、留下专属件
	var s := _tq_state([21], "jiusi", 958750)
	s.set_variable(20, 31)
	s.gold = 999999999
	s.gain_item(2530, 500)
	s.gain_item(3411, 100)
	var exc_first := _make_leg_weapon(s, 1415, 0, "p2|exc1")
	XTianqiWeakAffix.ensure_exclusive(exc_first, "w21", s)
	s.gear.append(exc_first)
	var plain_second := _make_leg_weapon(s, 1415, 0, "p2|plain2")
	s.gear.append(plain_second)
	s.gain_gear("weapon", 1415, -1)
	_check("p2_auto_spend_prefers_plain_over_exclusive", s.gear.size() == 1 and is_same(s.gear[0], exc_first), s.gear.size())

	# 2) 只剩带专属件时，未经确认直接扣（gain_gear / XCrafting.craft）绝不默默扣掉，并给明确提示
	var hint_unconfirmed := XGearSpend.hint(s, "weapon", 1415, 1, false)
	s.gain_gear("weapon", 1415, -1)
	var kept_on_direct := s.gear.size() == 1 and is_same(s.gear[0], exc_first) and hint_unconfirmed.contains("专属")
	var fake_recipe := {
		"id": 99999, "category": 0, "level": 1, "craftLevel": 1, "goldCost": 100,
		"success": 100, "successGain": 0, "xp": 0, "xpDeprac": 0, "craftMultiple": false,
		"materials": [{"type": "weapon", "id": 1415, "amount": 1}],
		"result": {"type": "item", "id": 1, "amount": 1},
	}
	var g_before := s.gold
	var craft_blocked := XCrafting.craft(s, fake_recipe, 0.0).is_empty() and s.gear.size() == 1 and s.gold == g_before
	_check("p2_unconfirmed_spend_and_craft_block_exclusive", kept_on_direct and craft_blocked,
		{"hint": hint_unconfirmed, "kept": kept_on_direct, "craft_blocked": craft_blocked})

	# 3) MVEventCore 指令 127 扣武器（只剩专属件）：弹出含专属提示的确认框，默认停取消；取消不扣且中止事件防白嫖；确认后成功扣掉
	var ev_list := [
		{"code": 127, "indent": 0, "parameters": [1415, 1, 0, 1, false]},
		{"code": 125, "indent": 0, "parameters": [0, 0, 7777]},
		{"code": 0, "indent": 0, "parameters": []},
	]
	var g0 := s.gold
	var ev_cancel := MVEventCore.new()
	ev_cancel.list = ev_list
	var req1 := ev_cancel.advance()
	var ask_has_exc := str(req1.get("kind", "")) == "message" \
		and "\n".join(req1.get("msg", {}).get("lines", [])).contains("专属·御风术（玛莎）") \
		and int(req1.get("msg", {}).get("default", -1)) == 1
	ev_cancel.waiting_frame().resume(1)  # 选「取消」
	var after_cancel := ev_cancel.advance()
	var cancel_ok := str(after_cancel.get("kind", "")) == "done" and s.gear.size() == 1 and s.gold == g0
	# 再跑一次选 0「确认消耗」：扣掉专属件并继续后续发奖
	var ev_ok := MVEventCore.new()
	ev_ok.list = ev_list
	ev_ok.advance()
	ev_ok.waiting_frame().resume(0)  # 选「确认消耗」
	var after_ok := ev_ok.advance()
	var confirm_ok := str(after_ok.get("kind", "")) == "done" and s.gear.is_empty() and s.gold == g0 + 7777
	_check("p2_event_spend_confirms_exclusive_and_blocks_free_reward", ask_has_exc and cancel_ok and confirm_ok,
		{"ask": ask_has_exc, "cancel": cancel_ok, "confirm": confirm_ok})

	# 4) 配方经确认作用域放行后成功扣掉
	var exc_craft := _make_leg_weapon(s, 1415, 0, "p2|exc_craft")
	XTianqiWeakAffix.ensure_exclusive(exc_craft, "w21", s)
	s.gear.append(exc_craft)
	var crafted: Dictionary = XGearSpend.run_with_exclusive(func(): return XCrafting.craft(s, fake_recipe, 0.0))
	_check("p2_confirmed_craft_spends_exclusive", not crafted.is_empty() and s.gear.is_empty())

	# 5) D548 传说带专属专项检查：试锋胚（65 级传说）带专属升阶到不朽破印阶、一键出售保护、法宝批量喂入保护
	var trial_exc := XTianqiBreaker.make("zhanfeng", XTianqiBreaker.TRIAL, s)
	s.register_gear(trial_exc, "p2|trial_exc")
	XTianqiWeakAffix.ensure_exclusive(trial_exc, "w21", s)
	s.gear.append(trial_exc)
	var leg_safe_sell := XSafeSell.reason(s, trial_exc) == "专属词条"
	# 法宝批量喂入保护（防一键喂入全部传说装备误吞带专属传说武器）
	var fabao_id := 0
	for r in XDB.table("Armors"):
		if r is Dictionary and XMagicWeapon.is_magic(r):
			fabao_id = int(r.id)
			break
	var feed_blocked := false
	if fabao_id > 0:
		var fb := XGear.create("armor", fabao_id, s)
		s.register_gear(fb, "p2|fb")
		feed_blocked = XFabaoFeed.reason(s, fb, trial_exc) == "含专属词条，不可喂入" \
			and not XFabaoFeed.eligible(s, fb, 4).any(func(x): return is_same(x, trial_exc))
	var up_trial := XTianqiBreaker.upgrade(s, trial_exc)
	var up_ok := up_trial.has("ok") and XTianqiWeakAffix.item_key(trial_exc) == "w21" \
		and XTianqiAffixRoll.quality_key(trial_exc) == "buxiu" \
		and (trial_exc.get("tianqi_affixes", []) as Array).size() == 5 and _leg_count(trial_exc) == 0
	_check("d548_legendary_exclusive_protections_and_trial_upgrade", leg_safe_sell and feed_blocked and up_ok,
		{"safe": leg_safe_sell, "feed": feed_blocked, "up": up_ok, "aff_n": (trial_exc.get("tianqi_affixes", []) as Array).size()})

	# 6) P2-4：真跑 Map139 事件 6（先 126 扣 20 龙鳞、再 127 扣武器 1577），取消后龙鳞、武器、钱、开关、自开关、变量全不变；确认后照原顺序扣完
	var _run_ev_until_done := func(ev: MVEventCore, answer_confirm: int, choice_answers := []) -> Dictionary:
		var saw_confirm := false
		var confirm_text := ""
		var pre_snap := {}
		var step := 0
		while step < 300:
			step += 1
			var req := ev.advance()
			var kind := str(req.get("kind", ""))
			if kind == "done":
				break
			var wf := ev.waiting_frame()
			if wf._wait == "gear_confirm":
				saw_confirm = true
				confirm_text = "\n".join(req.get("msg", {}).get("lines", []))
				var st := XState.current
				pre_snap = {"gold": st.gold, "items": st.items.duplicate(true), "gear": st.gear.size(),
					"sw": st.switches.duplicate(true), "ssw": st.self_switches.duplicate(true), "vars": st.variables.duplicate(true)}
				wf.resume(answer_confirm)
			elif wf._wait == "choice":
				var ans := int(choice_answers.pop_front()) if not choice_answers.is_empty() else 0
				wf.resume(ans)
			elif kind == "command":
				wf.resume(true)
			else:
				wf.resume(0)
		return {"saw": saw_confirm, "text": confirm_text, "snap": pre_snap}

	var s139 := _tq_state([1, 21], "jiusi", 958760)
	s139.map_id = 139
	s139.gold = 12345
	s139.gain_item(1757, 20)
	var w1577 := _make_leg_weapon(s139, 1577, 0, "m139|1577")
	XTianqiWeakAffix.ensure_exclusive(w1577, "w21", s139)
	s139.gear.append(w1577)
	var p139: Array = XDB.map(139).events[6].pages[1].list
	MVEventCore.fixed_random = 0.99  # var758=2 开封成功分支（扣 20 龙鳞 + 扣 1577 → 给 1688 + 开自开关 B）
	var ev139_c := MVInterpreter.new(self, 139, 6, p139)
	var r139_c: Dictionary = _run_ev_until_done.call(ev139_c, 1)
	var snap139: Dictionary = r139_c.snap
	var m139_cancel_intact: bool = bool(r139_c.saw) and str(r139_c.text).contains("专属·御风术（玛莎）") \
		and s139.item_count(1757) == 20 and s139.gear_count("weapon", 1577) == 1 \
		and s139.gear.any(func(g): return is_same(g, w1577)) \
		and s139.gear_count("weapon", 1687) == 0 and s139.gear_count("weapon", 1688) == 0 \
		and not s139.self_switch(139, 6, "B") and s139.gold == int(snap139.gold) \
		and JSON.stringify(s139.switches, "", true) == JSON.stringify(snap139.sw, "", true) \
		and JSON.stringify(s139.self_switches, "", true) == JSON.stringify(snap139.ssw, "", true) \
		and JSON.stringify(s139.variables, "", true) == JSON.stringify(snap139.vars, "", true)
	# 确认后再跑一次：20 片龙鳞和 1577 都扣掉，奖励 1688 到包、自开关 B 开启
	var ev139_ok := MVInterpreter.new(self, 139, 6, p139)
	var r139_ok: Dictionary = _run_ev_until_done.call(ev139_ok, 0)
	MVEventCore.fixed_random = -1.0
	var m139_confirm_ok: bool = bool(r139_ok.saw) and s139.item_count(1757) == 0 and s139.gear_count("weapon", 1577) == 0 \
		and not s139.gear.any(func(g): return is_same(g, w1577)) \
		and s139.gear_count("weapon", 1688) == 1 and s139.self_switch(139, 6, "B")
	_check("p2_4_map139_ev6_cancel_preserves_all", m139_cancel_intact and m139_confirm_ok,
		{"cancel": m139_cancel_intact, "confirm": m139_confirm_ok, "items": s139.item_count(1757), "w1577": s139.gear_count("weapon", 1577), "w1688": s139.gear_count("weapon", 1688)})

	# 7) P2-4：真跑 Map234 事件 46（连扣 67、53、71、72 四把武器，71/72 带专属），一次确认列出两把，取消后 4 把一件不少且状态全不变
	var s234 := _tq_state([21, 55], "jiusi", 958761)
	s234.map_id = 234
	s234.gold = 54321
	for wid in [67, 53]:
		var wp := _make_leg_weapon(s234, wid, 0, "m234|%d" % wid)
		s234.gear.append(wp)
	var w71 := _make_leg_weapon(s234, 71, 0, "m234|71")
	XTianqiWeakAffix.ensure_exclusive(w71, "w21", s234)
	s234.gear.append(w71)
	var w72 := _make_leg_weapon(s234, 72, 0, "m234|72")
	XTianqiWeakAffix.ensure_exclusive(w72, "w55", s234)
	s234.gear.append(w72)
	var p234: Array = XDB.map(234).events[46].pages[0].list
	var ev234_c := MVInterpreter.new(self, 234, 46, p234)
	var r234_c: Dictionary = _run_ev_until_done.call(ev234_c, 1, [0])
	var snap234: Dictionary = r234_c.snap
	var m234_cancel_intact: bool = bool(r234_c.saw) \
		and str(r234_c.text).contains("专属·御风术（玛莎）") and str(r234_c.text).contains("专属·破伤风射线（橙）") \
		and s234.gear_count("weapon", 67) == 1 and s234.gear_count("weapon", 53) == 1 \
		and s234.gear_count("weapon", 71) == 1 and s234.gear_count("weapon", 72) == 1 \
		and s234.gear_count("weapon", 70) == 0 and s234.gold == int(snap234.gold) \
		and JSON.stringify(s234.switches, "", true) == JSON.stringify(snap234.sw, "", true) \
		and JSON.stringify(s234.self_switches, "", true) == JSON.stringify(snap234.ssw, "", true) \
		and JSON.stringify(s234.variables, "", true) == JSON.stringify(snap234.vars, "", true)
	var ev234_ok := MVInterpreter.new(self, 234, 46, p234)
	var r234_ok: Dictionary = _run_ev_until_done.call(ev234_ok, 0, [0])
	var m234_confirm_ok: bool = bool(r234_ok.saw) and s234.gear_count("weapon", 67) == 0 and s234.gear_count("weapon", 53) == 0 \
		and s234.gear_count("weapon", 71) == 0 and s234.gear_count("weapon", 72) == 0
	# 西游档不走事件专属前瞻确认
	var sx := XState.new()
	sx.orb_seed = 958765
	sx.random_master = XRandomStream.hex64(958765)
	sx.party = [1]
	sx.battle_slots = [1, 0, 0, 0, 0]
	XState.current = sx
	XTextFix.sync_mode()
	var wx := _make_leg_weapon(sx, 71, 0, "xy|71")
	wx.tianqi_weak_affix = "w21"
	sx.gear.append(wx)
	var ev_xy := MVEventCore.new()
	ev_xy.list = [{"code": 127, "indent": 0, "parameters": [71, 1, 0, 1, false]}, {"code": 0, "indent": 0, "parameters": []}]
	var r_xy: Dictionary = _run_ev_until_done.call(ev_xy, 1)
	_check("p2_4_map234_ev46_cancel_preserves_all", m234_cancel_intact and m234_confirm_ok and not bool(r_xy.saw) and sx.gear_count("weapon", 71) == 0,
		{"cancel": m234_cancel_intact, "confirm": m234_confirm_ok, "xy_saw": r_xy.saw})

	# 8) P2-4：子事件（含中间显示/音效指令）取消时一路停到最外层父事件，父事件绝不发奖、不改开关
	var sp := _tq_state([21], "jiusi", 958762)
	sp.gold = 1000
	sp.gain_item(1, 5)
	var exc_sub := _make_leg_weapon(sp, 1415, 0, "p24|sub")
	XTianqiWeakAffix.ensure_exclusive(exc_sub, "w21", sp)
	sp.gear.append(exc_sub)
	var parent_ev := MVEventCore.new()
	parent_ev.list = [
		{"code": 125, "indent": 0, "parameters": [0, 0, 8888]},
		{"code": 121, "indent": 0, "parameters": [958, 958, 0]},
		{"code": 0, "indent": 0, "parameters": []},
	]
	var child_ev := MVEventCore.new()
	child_ev.list = [
		{"code": 126, "indent": 0, "parameters": [1, 1, 0, 3]},
		{"code": 250, "indent": 0, "parameters": [{"name": "Item3", "volume": 90, "pitch": 100, "pan": 0}]},
		{"code": 127, "indent": 0, "parameters": [1415, 1, 0, 1, false]},
		{"code": 0, "indent": 0, "parameters": []},
	]
	parent_ev._child = child_ev
	parent_ev._child_resumes_here = true
	var rsub: Dictionary = _run_ev_until_done.call(parent_ev, 1)
	_check("p2_4_sub_event_cancel_halts_parent_and_noop_skip", bool(rsub.saw) and parent_ev.halted \
		and sp.item_count(1) == 5 and sp.gear_count("weapon", 1415) == 1 \
		and sp.gold == 1000 and not sp.switch(958),
		{"saw": rsub.saw, "halted": parent_ev.halted, "i1": sp.item_count(1), "w": sp.gear_count("weapon", 1415), "gold": sp.gold, "sw": sp.switch(958)})

	# 9) 返修 4：112/413 循环扣同一把专属武器两轮，第一轮确认、第二轮必须再问，取消后第二把还在
	var _run_multi_confirm := func(ev: MVEventCore, answers: Array) -> Dictionary:
		var confirms := 0
		var step := 0
		while step < 200:
			step += 1
			var req := ev.advance()
			var kind := str(req.get("kind", ""))
			if kind == "done":
				break
			var wf := ev.waiting_frame()
			if wf._wait == "gear_confirm":
				confirms += 1
				var ans := int(answers.pop_front()) if not answers.is_empty() else 1
				wf.resume(ans)
			elif kind == "command":
				wf.resume(true)
			else:
				wf.resume(0)
		return {"confirms": confirms, "halted": ev.halted}

	var slp := _tq_state([21], "jiusi", 958766)
	for tag in ["lp1", "lp2"]:
		var wl := _make_leg_weapon(slp, 1415, 0, "p24|%s" % tag)
		XTianqiWeakAffix.ensure_exclusive(wl, "w21", slp)
		slp.gear.append(wl)
	var ev_loop := MVEventCore.new()
	ev_loop.list = [
		{"code": 112, "indent": 0, "parameters": []},
		{"code": 127, "indent": 1, "parameters": [1415, 1, 0, 1, false]},
		{"code": 122, "indent": 1, "parameters": [958, 958, 1, 0, 1]},
		{"code": 111, "indent": 1, "parameters": [1, 958, 0, 2, 1]},  # var[958] >= 2
		{"code": 113, "indent": 2, "parameters": []},
		{"code": 412, "indent": 1, "parameters": []},
		{"code": 413, "indent": 0, "parameters": []},
		{"code": 0, "indent": 0, "parameters": []},
	]
	var r_loop: Dictionary = _run_multi_confirm.call(ev_loop, [0, 1])
	_check("p2_4_loop_413_reconfirms_second_round", int(r_loop.confirms) == 2 and bool(r_loop.halted) \
		and slp.gear_count("weapon", 1415) == 1,
		{"confirms": r_loop.confirms, "halted": r_loop.halted, "left": slp.gear_count("weapon", 1415)})

	# 10) 返修 4：119 跳标签回到同一段扣料，第一轮确认、第二轮必须再问，取消后第二把还在
	var sjmp := _tq_state([21], "jiusi", 958767)
	for tag in ["jp1", "jp2"]:
		var wj := _make_leg_weapon(sjmp, 1415, 0, "p24|%s" % tag)
		XTianqiWeakAffix.ensure_exclusive(wj, "w21", sjmp)
		sjmp.gear.append(wj)
	var ev_jmp := MVEventCore.new()
	ev_jmp.list = [
		{"code": 118, "indent": 0, "parameters": ["again"]},
		{"code": 127, "indent": 0, "parameters": [1415, 1, 0, 1, false]},
		{"code": 122, "indent": 0, "parameters": [959, 959, 1, 0, 1]},
		{"code": 111, "indent": 0, "parameters": [1, 959, 0, 2, 4]},  # var[959] < 2
		{"code": 119, "indent": 1, "parameters": ["again"]},
		{"code": 412, "indent": 0, "parameters": []},
		{"code": 0, "indent": 0, "parameters": []},
	]
	var r_jmp: Dictionary = _run_multi_confirm.call(ev_jmp, [0, 1])
	_check("p2_4_jump_119_reconfirms_second_round", int(r_jmp.confirms) == 2 and bool(r_jmp.halted) \
		and sjmp.gear_count("weapon", 1415) == 1,
		{"confirms": r_jmp.confirms, "halted": r_jmp.halted, "left": sjmp.gear_count("weapon", 1415)})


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


func _test_p3_messages_and_cards() -> void:
	var s := _tq_state([21, 23, 3], "jiusi", 958850)
	# P2-3：蓄雷与一坤年之威卡面补充死亡／落雷保留边界
	var w23_txt := XTianqiWeakCard.body_text("w23", s)
	var w3_txt := XTianqiWeakCard.body_text("w3", s)
	_check("p2_3_w23_and_w3_card_boundary_text", w23_txt.contains("保留满格") and w23_txt.contains("已倒") \
		and w3_txt.contains("原会追加") and w3_txt.contains("不消耗传球"), {"w23": w23_txt, "w3": w3_txt})
	# P3-1：异化结算与破印消息共用掉落短标、无双层括号
	var sw := _make_leg_weapon(s, 1416, 0, "p3|sw")
	XTianqiWeakAffix.ensure_exclusive(sw, "w21", s)
	var wt := XTianqiWeakCard.short_tag(sw, s)
	var msg_line := "获得 " + str(sw.name) + (" · " + wt if wt != "" else "")
	_check("p3_1_short_tag_no_double_parens", wt == "专属·御风术（玛莎）" and not msg_line.contains("））") and msg_line.contains(" · 专属·御风术（玛莎）"), msg_line)

	# P3-4：异化工坊分解、取核确认文案均含专属销毁提示（复用吸取同句），无专属件不含
	s.set_variable(20, 31)
	XTianqiAlienGear.attach(s, sw, "war", "qinran", "")
	s.gear.append(sw)
	var plain_al := _make_leg_weapon(s, 1416, 0, "p3|plain_al")
	XTianqiAlienGear.attach(s, plain_al, "war", "qinran", "")
	s.gear.append(plain_al)
	var ws := XAlienWorkshop.new()
	ws.selected = str(XAlienation.mark(sw).uid)
	ws.confirming = true
	var flat_dism := XAlienWorkshop.flatten(ws.build())
	var dism_has := flat_dism.any(func(n): return str(n.get("text", "")).contains("专属·御风术（玛莎），其专属词条会一并销毁"))
	ws.confirming = false
	ws.confirming_core = true
	var flat_core := XAlienWorkshop.flatten(ws.build())
	var core_has := flat_core.any(func(n): return str(n.get("text", "")).contains("专属·御风术（玛莎），其专属词条会一并销毁"))
	ws.selected = str(XAlienation.mark(plain_al).uid)
	var flat_plain := XAlienWorkshop.flatten(ws.build())
	var plain_clean := not flat_plain.any(func(n): return str(n.get("text", "")).contains("专属词条会一并销毁"))
	ws.free()
	_check("p3_4_alien_workshop_dismantle_core_confirm_warns_exclusive", dism_has and core_has and plain_clean,
		{"dism": dism_has, "core": core_has, "plain_clean": plain_clean})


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


func _test_real_kill_save_reload_flow() -> void:
	# 复核报告同款真实链路：炼狱、玛莎、种子 958806，战前落盘隔离档 → 真用风旋术 4507 击杀 30 层守层者（自然掉落，无手填）→
	# 两次读回同一战前档逐件比对 → 真 XEquipment.change 换装 → 落盘切另档零串档 → 读回原档入战验证按敏捷结算 → 判负读档重来同招伤害一致
	var t30 := _guardian_troop(30)
	var s := _tq_state([21], "lianyu", 958806)
	s.set_variable(20, 30)
	var a21: XActor = s.actor(21)
	a21._lv = 80
	for sid in [4507, 10707]:
		if not a21.skill_ids.has(sid):
			a21.skill_ids.append(sid)
	a21.recover_all()
	a21.mp = 99999
	var sv3 := XSave.save(3)
	var run_kill := func() -> Dictionary:
		var ok_ld := XSave.load_slot(3)
		var st := XState.current
		var act21: XActor = st.actor(21)
		act21.mp = 99999
		var lg := XBattleLogic.new()
		lg.setup(t30, st)
		for i in range(1, lg.enemies.size()):
			lg.enemies[i].hp = 0
		var boss: XEnemy = lg.enemies[0]
		boss.hp = 1
		lg.act(act21, XDB.rec("Skills", 4507), boss)
		var won := lg.enemies.all(func(e): return e.is_dead())
		var rew := lg.rewards()
		lg.grant(rew)
		lg.end_battle(0)
		return {"ld": ok_ld, "won": won, "gear": JSON.stringify(st.gear, "", true), "state": st}
	var k1: Dictionary = run_kill.call()
	var k2: Dictionary = run_kill.call()
	var st2: XState = k2.state
	var exc_list := st2.gear.filter(func(g): return XTianqiWeakAffix.item_key(g) == "w21")
	_check("real_kill_f30_reload_identical_and_drops_exclusive", sv3 and bool(k1.ld) and bool(k2.ld) \
		and bool(k1.won) and bool(k2.won) \
		and str(k1.gear) == str(k2.gear) and not exc_list.is_empty(),
		{"sv3": sv3, "won": [k1.won, k2.won], "same": str(k1.gear) == str(k2.gear), "exc_n": exc_list.size(), "gear_n": st2.gear.size()})
	if exc_list.is_empty():
		return
	var got_exc: Dictionary = exc_list[0]
	var a21_2: XActor = st2.actor(21)
	var eq_ok := XEquipment.change(st2, a21_2, 0, got_exc)
	var sv4 := XSave.save(4)
	# 切到一份空档确认零串档，再读回 4
	var empty_s := _tq_state([14], "lianyu", 958807)
	var sv5 := XSave.save(5)
	var ld5 := XSave.load_slot(5)
	var other_clean := sv5 and ld5 and not XState.current.gear.any(func(g): return XTianqiWeakAffix.item_key(g) == "w21")
	var ld4 := XSave.load_slot(4)
	var st3 := XState.current
	var a21_3: XActor = st3.actor(21)
	a21_3.recover_all()
	a21_3.mp = 99999
	# 验证入战后风旋术按敏捷结算，且真判负→读档重来→再放同招结果稳定且专属仍在
	var lg_a := XBattleLogic.new()
	lg_a.setup(1, st3)
	var e_a: XEnemy = lg_a.enemies[0]
	e_a.add_param(0, 5000000.0)
	e_a.param_refresh()
	e_a.hp = e_a.param(0)
	var spec_a := XDamage.card_damage_spec(XDB.rec("Skills", 4507), a21_3)
	var agi_swapped := XTianqiWeakAffix.active_keys(lg_a, a21_3).has("w21") \
		and float(spec_a.get("stats", {}).get("agi", 0.0)) > 0.0 \
		and float(spec_a.get("stats", {}).get("mat", 0.0)) == 0.0
	var hp_before_a := e_a.hp
	lg_a.act(a21_3, XDB.rec("Skills", 4507), e_a)
	var dmg_a := hp_before_a - e_a.hp
	# 模拟我方归零判负 → end_battle(2) → 读档 4 重来再放同招
	a21_3.hp = 0
	a21_3.add_new_state(1)
	var defeated := lg_a.actors.all(func(a): return a.is_dead())
	lg_a.end_battle(2)
	var ld4b := XSave.load_slot(4)
	var st4 := XState.current
	var a21_4: XActor = st4.actor(21)
	a21_4.recover_all()
	a21_4.mp = 99999
	var lg_b := XBattleLogic.new()
	lg_b.setup(1, st4)
	var e_b: XEnemy = lg_b.enemies[0]
	e_b.add_param(0, 5000000.0)
	e_b.param_refresh()
	e_b.hp = e_b.param(0)
	var hp_before_b := e_b.hp
	lg_b.act(a21_4, XDB.rec("Skills", 4507), e_b)
	var dmg_b := hp_before_b - e_b.hp
	var still_active := XTianqiWeakAffix.item_key(a21_4.equips[0]) == "w21" and XTianqiWeakAffix.active_keys(lg_b, a21_4).has("w21")
	lg_b.end_battle(0)
	_check("real_equip_disk_save_defeat_reload_ok", sv4 and ld4 and ld4b and eq_ok and other_clean and agi_swapped and defeated and still_active and dmg_a > 0.0 and dmg_b > 0.0,
		{"sv4": sv4, "ld4": ld4, "eq": eq_ok, "other": other_clean, "agi": agi_swapped, "defeat": defeated, "still": still_active, "dmg_a": dmg_a, "dmg_b": dmg_b})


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


func refresh_events() -> void:
	pass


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
