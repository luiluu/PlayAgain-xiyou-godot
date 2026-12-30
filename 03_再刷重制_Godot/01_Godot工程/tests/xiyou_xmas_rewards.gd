extends Node
## T800 圣诞活动 E 卡（XXmasRewards）专项：
## 一、套装 351：表外记录只在西游档、4／6 件八维按穿戴者累计；套装表不带 bResult（替补穿着不进 team_drop_factor）；
## 二、套装掉率：只看出战者、全队取件数最高一人（不相加）；只放大分母 > 1／低于 100% 的行，必掉行不放大并打 xmas_sure；
##    没穿套时 drop_chances 与关掉模块逐字相同；地图／图鉴预览同口径；
## 三、4 件多掷：只首领、只普通概率行、过挂机屏蔽、每场一次、倒下即发锁着也在胜利时发；
## 四、6 件上浮：七档升一档封顶不朽、神话不动、活动件不动、词缀不动；
## 五、坐骑资格表（三档×简单～天灾×真洪荒、地狱／越界难度）、保底到线必出、自然出清零、发不进不清、只写一次、
##    倒下即发锁着照发、不吃套装、存读往返；输了／逃了不写；树根热红酒按档；
## 六、闸口：启封档与普通战斗不进分支、不建键。
## 八（R1 P3-1）：套装 2／4／6 件效果进正式详情（XHelpCard.detail_rows）与悬浮说明卡（XHelpCard.content），非套装件不动。
## 七（R1）：圣诞取数走本场独立子流：深渊（元素之王赐福地图）首领、穿 4 件、倒下即发锁着，开／关圣诞结算
##    共享奖励流的取数序列逐条相同、赐福读到同一个值、入包一致；圣诞子流另有取数；快照往返带上圣诞子流。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var kit: Kit

const FIX_ENEMY := 9729       # 测试用表外敌人（圣诞号段末尾，活动门控）
const FIX_NORMAL := 9728      # 不是首领的同掉落敌人
const ARMOR_EPIC := 108       # 史诗（旧档 4）
const ARMOR_LEGEND := 128     # 传说（旧档 6）
const ARMOR_IMMORTAL := 649   # 不朽（旧档 8）
const ARMOR_MYTH := 130       # 神话（旧档 12）
const ABYSS_MAP := 38         # 第二层深渊（XElementalKing.SECOND_LAYER）


## 共享奖励流替身：第 hit_at 次及之前取数给 0（必中），之后给 0.5；照常记 journal，用来比对开／关圣诞时的取数序列。
## hit_at 定在关圣诞时赐福那一次：若圣诞多掷占了共享流，赐福被挤到 0.5 上就不中（复核 P2-1 的复现）
class TapeStream extends XRandomStream:
	var hit_at := -1
	func _take(kind: String, reason: String, event_key: String):
		var value = (0.0 if draws <= hit_at else 0.5) if kind == "float" else 2147483648
		journal.append({"domain": domain, "ordinal": draws, "kind": kind, "reason": reason, "event": event_key, "value": value})
		draws += 1
		return value


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(1000))


func _state(diff := 6) -> XState:
	var s := XState.new_game_blank()
	s.orb_seed = 20261221
	s.random_master = XRandomStream.hex64(20261221)
	XState.current = s
	for id in [1, 2, 3, 4, 5, 6]:
		if not s.party.has(id):
			s.add_actor(id)
	s.init_battle_slots()
	for i in 5:
		s.set_battle_slot(i, [1, 2, 3, 4, 5][i])
	for a in s.members():
		a.recover_all()
	s.difficulty = diff
	return s


## 给角色穿 n 件圣诞套（照部位放进对应格；99 级免得开战按需求等级卸下）
func _wear_suit(s: XState, a: XActor, n: int) -> void:
	if a.level < 99:
		a.change_level(99)
	for i in a.equips.size():
		a.equips[i] = null
	var items := []
	if n >= 6:
		items.append(XXmasGear.create(s, "weapon", XXmas.WEAPON_GIFT_BAG))
	for b in [XXmas.ARMOR_HAT, XXmas.ARMOR_ROBE, XXmas.ARMOR_PANTS, XXmas.ARMOR_BOOTS, XXmas.ARMOR_SHADOW]:
		if items.size() < n:
			items.append(XXmasGear.create(s, "armor", b))
	var slots := a.equip_slots()
	for it in items:
		for i in slots.size():
			if int(slots[i]) == int(it.etypeId) and a.equips[i] == null:
				a.equips[i] = it
				break


func _register_fixtures() -> void:
	var base := XDB.rec("Enemies", 1).duplicate(true)
	base["dropItems"] = [
		{"kind": 3, "dataId": ARMOR_EPIC, "denominator": 1.0001},   # 普通概率行（分母 > 1）
		{"kind": 3, "dataId": ARMOR_LEGEND, "denominator": 1},      # 数据上的必掉
		{"kind": 1, "dataId": 7, "denominator": 4},
	]
	var boss := base.duplicate(true)
	boss["note"] = "<boss>\n<Enemy Drops>\nArmor %d: 50%%\nArmor %d: 100%%\n</Enemy Drops>" % [ARMOR_EPIC, ARMOR_LEGEND]
	boss["name"] = "测试首领"
	XXmasRecords.register_rec("Enemies", FIX_ENEMY, boss, false)
	var plain := base.duplicate(true)
	plain["note"] = ""
	plain["name"] = "测试小怪"
	XXmasRecords.register_rec("Enemies", FIX_NORMAL, plain, false)


func _logic(s: XState, enemy_ids: Array, seed_hex := "00000000000000aa") -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(1, s)
	lg.random = XBattleRandom.create(seed_hex)
	var es := []
	for id in enemy_ids:
		var e := XEnemy.new().setup(int(id), s.difficulty)
		e.hp = 0.0
		e.add_state(1)
		es.append(e)
	lg.enemies = es
	return lg


func _top_logic(s: XState, tier: int, seed_hex := "00000000000000bb") -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(XXmasTrial.troop_id(XXmasTrial.KIND_TOP, tier), s)
	lg.random = XBattleRandom.create(seed_hex)
	for e in lg.enemies:
		e.hp = 0.0
		e.add_state(1)
	return lg


func _run() -> void:
	kit = Kit.new("xiyou_xmas_rewards")
	XXmas.ENABLED = true
	XXmas.TODAY_OVERRIDE = "2026-12-21"
	XXmasRecords.clear_cache()
	_register_fixtures()
	_suit_record()
	_drop_rows()
	_extra_roll()
	_uplift()
	_mount_plan()
	_mount_pity()
	_root_wine()
	_gates()
	_abyss_isolation()
	_detail_rows()
	XXmasRecords.unregister_rec("Enemies", FIX_ENEMY)
	XXmasRecords.unregister_rec("Enemies", FIX_NORMAL)
	XXmas.reset_clock_overrides()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 一、套装 351 ----
func _suit_record() -> void:
	var s := _state()
	var rec := XDB.rec("EquipSuits", XXmasRewards.SUIT_ID)
	_check("suit_rec_xiyou", not rec.is_empty() and (rec.bonuses as Array).size() == 2, rec)
	var no_bresult := true
	for b in rec.get("bonuses", []):
		for i in 3:
			if float(b.bResultPlus[i]) != 0.0 or float(b.bResultRate[i]) != 1.0:
				no_bresult = false
	_check("suit_rec_no_bresult", no_bresult)
	var a: XActor = s.battle_members()[0]
	_wear_suit(s, a, 3)
	_check("suit_3_no_param", is_equal_approx(XEquipSuits.value(a, "param", 0, true), 1.0) and int(XEquipSuits.counts(a).get(351, 0)) == 3, XEquipSuits.counts(a))
	_wear_suit(s, a, 4)
	_check("suit_4_param", is_equal_approx(XEquipSuits.value(a, "param", 2, true), XXmasRewards.PARAM_RATE_4))
	_wear_suit(s, a, 6)
	_check("suit_6_param", int(XEquipSuits.counts(a).get(351, 0)) == 6 and is_equal_approx(XEquipSuits.value(a, "param", 7, true), XXmasRewards.PARAM_RATE_4 * XXmasRewards.PARAM_RATE_6), XEquipSuits.counts(a))
	_check("suit_lines", XXmasRewards.suit_lines(351).size() == 3 and XXmasRewards.suit_lines(120).is_empty())
	# 替补：第 6 人不出战，穿 6 件；出战者没穿
	var bench: XActor = s.actor(6)
	_wear_suit(s, a, 0)
	_wear_suit(s, bench, 6)
	_check("bench_in_members_not_battle", s.members().has(bench) and not s.battle_members().has(bench))
	var lg := _logic(s, [FIX_NORMAL])
	_check("bench_not_counted_battle", is_equal_approx(XXmasRewards.drop_mult(lg), 1.0) and XXmasRewards.suit_pieces(lg.actors) == 0)
	_check("bench_not_counted_preview", is_equal_approx(XXmasRewards.preview_mult(s), 1.0))
	var f_with := XMapTransfer.team_drop_factor(s)
	_wear_suit(s, bench, 0)
	var f_without := XMapTransfer.team_drop_factor(s)
	_check("bench_team_drop_factor_untouched", is_equal_approx(f_with, f_without), [f_with, f_without])
	# 启封档读不到 351
	var tq := Kit.new_game()
	XState.current = tq
	_check("suit_rec_hidden_tianqi", XDB.rec("EquipSuits", XXmasRewards.SUIT_ID).is_empty())
	XState.current = s


# ---- 二、套装掉率 ----
func _drop_rows() -> void:
	var s := _state()
	var lg := _logic(s, [FIX_ENEMY])
	var e: XEnemy = lg.enemies[0]
	var base := lg.drop_chances(e)
	XXmasRewards.ENABLED = false
	var off := lg.drop_chances(e)
	XXmasRewards.ENABLED = true
	_check("no_suit_rows_identical", JSON.stringify(base) == JSON.stringify(off), [base, off])
	_check("no_suit_no_sure_key", base.all(func(r): return not r.has("xmas_sure")))
	var a1: XActor = s.battle_members()[0]
	var a2: XActor = s.battle_members()[1]
	_wear_suit(s, a1, 2)
	_wear_suit(s, a2, 2)
	_check("team_max_not_sum_2", is_equal_approx(XXmasRewards.drop_mult(lg), 1.0 + XXmasRewards.DROP_BONUS[2]), XXmasRewards.drop_mult(lg))
	var rows := lg.drop_chances(e)
	var ok_mult := rows.size() == base.size()
	for i in mini(rows.size(), base.size()):
		var r: Dictionary = rows[i]
		var b: Dictionary = base[i]
		var sure := bool(r.get("xmas_sure", false))
		var want := float(b.chance) * (1.0 if sure else 1.0 + XXmasRewards.DROP_BONUS[2])
		if not is_equal_approx(float(r.chance), want):
			ok_mult = false
	_check("rows_amplified_only_rolling", ok_mult, [rows, base])
	var sure_ids := rows.filter(func(r): return r.get("xmas_sure", false)).map(func(r): return int(r.id))
	_check("sure_rows_marked", sure_ids.size() == 2 and sure_ids.all(func(x): return x == ARMOR_LEGEND), sure_ids)
	_wear_suit(s, a2, 4)
	_check("team_max_4", is_equal_approx(XXmasRewards.drop_mult(lg), 1.0 + XXmasRewards.DROP_BONUS[4]))
	_check("preview_same_mult", is_equal_approx(XXmasRewards.preview_mult(s), XXmasRewards.drop_mult(lg)))
	var pv := XMapTransfer.drops(s, XDB.rec("Enemies", FIX_ENEMY), 0.2)
	var pv_epic = pv.filter(func(r): return int(r.id) == ARMOR_EPIC and float(r.rate) < 100.0)
	var pv_leg = pv.filter(func(r): return int(r.id) == ARMOR_LEGEND)
	_check("preview_rolling_row", not pv_epic.is_empty() and is_equal_approx(float(pv_epic[0].rate), XPower.js_round(0.2 / 1.0001 * 1.6 * 100000.0) / 1000.0), pv)
	_check("preview_sure_row_unscaled", not pv_leg.is_empty() and is_equal_approx(float(pv_leg[0].rate), 20.0), pv_leg)
	_wear_suit(s, a1, 0)
	_wear_suit(s, a2, 0)


# ---- 三、4 件多掷 ----
func _extra_roll() -> void:
	var s := _state()
	var a1: XActor = s.battle_members()[0]
	_wear_suit(s, a1, 4)
	var hits := 0
	var bad := []
	var once := true
	for k in 40:
		var lg := _logic(s, [FIX_ENEMY, FIX_NORMAL], "%016x" % (1000 + k))
		var ex := XXmasRewards.extra_drops(lg)
		if JSON.stringify(ex) != JSON.stringify(XXmasRewards.extra_drops(lg)):
			once = false
		for d in ex:
			if int(d.id) == ARMOR_LEGEND or not bool(d.get("xmas_extra", false)):  # 必掉行（分母 1／100%）不多掷
				bad.append(d)
			hits += 1
	_check("extra_only_rolling_rows_of_boss", bad.is_empty() and hits > 0, [hits, bad])
	_check("extra_cached_once", once)
	_wear_suit(s, a1, 3)
	var lg3 := _logic(s, [FIX_ENEMY])
	_check("extra_needs_4", XXmasRewards.extra_drops(lg3).is_empty())
	_wear_suit(s, a1, 4)
	var lgn := _logic(s, [FIX_NORMAL])
	_check("extra_not_for_non_boss", XXmasRewards.extra_drops(lgn).is_empty())
	# 倒下即发锁着：多掷照发（找一场多掷出了防具的；敌人开战时掷神话用世界随机流，所以直接用找到的那一场，不按种子重建）
	var found: XBattleLogic = null
	for k in 40:
		var lg := _logic(s, [FIX_ENEMY], "%016x" % (2000 + k))
		if (lg.rewards().drops as Array).any(func(d): return d.get("xmas_extra", false) and int(d.kind) == 3):
			found = lg
			break
	_check("extra_found_battle", found != null)
	if found != null:
		var r := found.rewards()
		var ex := (r.drops as Array).filter(func(d): return d.get("xmas_extra", false) and int(d.kind) == 3)
		found.drop_lock = true
		var before := s.gear.size()
		found.grant(r)
		var got := s.gear.slice(before).filter(func(g): return int(g.base) == ARMOR_EPIC).size()
		_check("extra_granted_under_drop_lock", ex.size() > 0 and got == ex.size(), [ex.size(), got])
	_wear_suit(s, a1, 0)


# ---- 四、6 件上浮 ----
func _uplift() -> void:
	var s := _state()
	var it := func(id: int) -> Dictionary:
		return XGear.create_prestige_drop("armor", id, s)
	var epic: Dictionary = it.call(ARMOR_EPIC)
	var affs = JSON.stringify(epic.get("affixIds", []))
	_check("uplift_epic_to_legend", XXmasRewards.uplift_item(epic) and XQuality.grade(epic) == 4 and str(epic.meta.quality) == "6" and JSON.stringify(epic.get("affixIds", [])) == affs, epic.meta)
	var leg: Dictionary = it.call(ARMOR_LEGEND)
	_check("uplift_legend_to_immortal", XXmasRewards.uplift_item(leg) and XQuality.grade(leg) == 5 and str(leg.meta.ici) == "9", leg.meta)
	var imm: Dictionary = it.call(ARMOR_IMMORTAL)
	_check("uplift_cap_immortal", not XXmasRewards.uplift_item(imm) and XQuality.grade(imm) == 5)
	var myth: Dictionary = it.call(ARMOR_MYTH)
	_check("uplift_myth_untouched", not XXmasRewards.uplift_item(myth) and XQuality.grade(myth) == 6)
	var hat := XXmasGear.create(s, "armor", XXmas.ARMOR_HAT)
	var hq := XQuality.grade(hat)
	_check("uplift_xmas_untouched", not XXmasRewards.uplift_item(hat) and XQuality.grade(hat) == hq)
	# 实战：6 件出战者，倒下即发／胜利发的装备有的升档，没有越过不朽
	var a1: XActor = s.battle_members()[0]
	_wear_suit(s, a1, 6)
	var lg := _logic(s, [FIX_NORMAL])
	_check("uplift_on_6", XXmasRewards.uplift_on(lg))
	var before := s.gear.size()
	var drops := []
	for k in 60:
		drops.append({"kind": 3, "id": ARMOR_EPIC})
	lg.gain_drops(drops)
	var news := s.gear.slice(before)
	var up := news.filter(func(g): return g.get("xmas_uplift", false)).size()
	_check("uplift_some_not_all", news.size() == 60 and up > 0 and up < 60 and news.all(func(g): return XQuality.grade(g) <= XXmasRewards.GRADE_IMMORTAL), [news.size(), up])
	_wear_suit(s, a1, 4)
	var lg4 := _logic(s, [FIX_NORMAL])
	_check("uplift_off_4", not XXmasRewards.uplift_on(lg4))
	_wear_suit(s, a1, 0)


# ---- 五、坐骑 ----
func _keys(ctx: Dictionary) -> Array:
	return XXmasRewards.mount_plan(ctx).map(func(m): return str(m.key))


func _mount_plan() -> void:
	var top := func(tier: int, diff: int, save_diff: int, hh := false) -> Dictionary:
		return {"kind": "top", "tier": tier, "difficulty": diff, "save_difficulty": save_diff, "honghuang": hh}
	_check("plan_easy_t1", _keys(top.call(0, 2, 2)) == ["dog"])
	_check("plan_normal_t3", _keys(top.call(2, 3, 3)) == ["dog"])
	_check("plan_hard_t2", _keys(top.call(1, 4, 4)) == ["dog", "elk"])
	_check("plan_hell_t3", _keys(top.call(2, 5, 5)) == ["dog", "elk"])
	_check("plan_calamity_t2", _keys(top.call(1, 6, 6)) == ["dog", "elk"])
	_check("plan_calamity_t3", _keys(top.call(2, 6, 6)) == ["dog", "elk", "king_6", "sleigh_6"])
	_check("plan_hh_t3", _keys(top.call(2, 8, 6, true)) == ["dog", "elk", "king_hh", "sleigh_hh"])
	_check("plan_hh_t1", _keys(top.call(0, 8, 6, true)) == ["dog", "elk"])
	_check("plan_odd_diff_no_rare", _keys(top.call(2, 6, 8, false)) == ["dog", "elk"])
	_check("plan_root_none", _keys({"kind": "root", "tier": 2, "difficulty": 6, "save_difficulty": 6}).is_empty())
	var ns := XXmasRewards.mount_plan(top.call(2, 6, 6)).map(func(m): return int(m.n))
	_check("plan_denominators_6", ns == [50, 120, 500, 888])
	ns = XXmasRewards.mount_plan(top.call(2, 8, 6, true)).map(func(m): return int(m.n))
	_check("plan_denominators_hh", ns == [50, 120, 300, 666])


func _mount_pity() -> void:
	var s := _state(6)
	# 套装 6 件出战也不改坐骑掷法
	_wear_suit(s, s.battle_members()[0], 6)
	var lg := _top_logic(s, 2)
	_check("top_ctx", str(XXmasTrial.context(lg).get("kind", "")) == "top")
	var r := lg.rewards()
	var first := JSON.stringify(XXmasRewards.battle_drops(lg))
	_check("battle_drops_cached", first == JSON.stringify(XXmasRewards.battle_drops(lg)))
	_check("no_flags_before_grant", XXmasRewards.pity_of(s, "dog") == 0 and not XXmas.peek_data(s).has("rewards"))
	lg.grant(r)
	var plan: Array = lg.get_meta(XXmasRewards.META).plan
	var ok := plan.size() == 4
	for p in plan:
		var want := 0 if bool(p.hit) else 1
		if XXmasRewards.pity_of(s, str(p.key)) != want:
			ok = false
	_check("pity_after_first_win", ok, plan)
	# 到线必出：雪橇犬 49 → 第 50 场必出；麋鹿王天灾 499
	var sec: Dictionary = XXmas.ensure_section(s, "rewards")
	sec.pity["dog"] = 49
	sec.pity["king_6"] = 499
	sec.pity["sleigh_hh"] = 665
	var n_before := s.gear.filter(func(g): return int(g.base) == XXmas.ARMOR_MOUNT_DOG).size()
	var lg2 := _top_logic(s, 2, "00000000000000c1")
	var r2 := lg2.rewards()
	var dog_d = (r2.drops as Array).filter(func(d): return d.get("xmas_mount", false) and str(d.xmas_key) == "dog")
	_check("pity_forced_hit", dog_d.size() == 1 and (r2.drops as Array).any(func(d): return d.get("xmas_key", "") == "king_6"))
	lg2.drop_lock = true
	lg2.grant(r2)
	var dogs := s.gear.filter(func(g): return int(g.base) == XXmas.ARMOR_MOUNT_DOG)
	_check("pity_granted_under_lock", dogs.size() == n_before + 1 and XXmasRewards.pity_of(s, "dog") == 0 and XXmasRewards.pity_of(s, "king_6") == 0, [dogs.size(), n_before])
	_check("mount_bound", XXmasGear.is_bound(dogs[-1]) and not XStarWarehouse.push_dct(dogs[-1]) and XXmasGear.is_xmas(dogs[-1]))
	_check("history_mounts", XXmas.has_history(s, XXmasRewards.HISTORY_MOUNTS, XXmas.ARMOR_MOUNT_DOG) and XXmas.has_history(s, XXmasRewards.HISTORY_MOUNTS, XXmas.ARMOR_MOUNT_ELK_KING))
	_check("hh_pity_untouched_on_calamity", XXmasRewards.pity_of(s, "sleigh_hh") == 665)
	# 只写一次
	var dog_p := XXmasRewards.pity_of(s, "dog")
	lg2._rewards_granted = false
	lg2.grant(r2)
	_check("commit_once", XXmasRewards.pity_of(s, "dog") == dog_p and s.gear.filter(func(g): return int(g.base) == XXmas.ARMOR_MOUNT_DOG).size() == dogs.size())
	# 结算里被清掉（没真入包）：不清保底，下场仍到线
	sec.pity["dog"] = 49
	var lg3 := _top_logic(s, 2, "00000000000000c2")
	var r3 := lg3.rewards()
	r3.drops = (r3.drops as Array).filter(func(d): return not d.get("xmas_mount", false))
	lg3.grant(r3)
	_check("not_granted_keeps_pity", XXmasRewards.pity_of(s, "dog") == 50 and s.gear.filter(func(g): return int(g.base) == XXmas.ARMOR_MOUNT_DOG).size() == dogs.size())
	# 输／逃（不走 grant）不写
	sec.pity["dog"] = 10
	var lg4 := _top_logic(s, 2, "00000000000000c3")
	lg4.rewards()
	lg4.end_battle(2)
	_check("loss_no_write", XXmasRewards.pity_of(s, "dog") == 10)
	# 真洪荒第三档用洪荒计数
	s.set_switch(2483, true)
	sec.pity["sleigh_hh"] = 665
	var lg5 := _top_logic(s, 2, "00000000000000c4")
	var r5 := lg5.rewards()
	_check("hh_forced_sleigh", (r5.drops as Array).any(func(d): return d.get("xmas_key", "") == "sleigh_hh") and not (r5.drops as Array).any(func(d): return str(d.get("xmas_key", "")).ends_with("_6")))
	lg5.grant(r5)
	_check("hh_sleigh_granted", XXmasRewards.pity_of(s, "sleigh_hh") == 0 and XXmas.has_history(s, XXmasRewards.HISTORY_MOUNTS, XXmas.ARMOR_MOUNT_SLEIGH))
	s.set_switch(2483, false)
	# 坐骑不吃套装：掉落项不在 drop_chances 里，4 件多掷也没有坐骑
	var ex := XXmasRewards.extra_drops(lg5)
	_check("mounts_not_in_extra", not ex.any(func(d): return XXmas.MOUNT_DROP_IDS.has(int(d.id))))
	# 存读往返
	sec.pity["elk"] = 77
	var d := s.to_dict()
	var back := XState.from_dict(JSON.parse_string(JSON.stringify(d)))
	_check("pity_roundtrip", XXmasRewards.pity_of(back, "elk") == 77 and XXmas.has_history(back, XXmasRewards.HISTORY_MOUNTS, XXmas.ARMOR_MOUNT_DOG))
	XState.current = s


func _root_wine() -> void:
	var s := _state(4)
	for tier in 3:
		var w0 := XXmas.wine(s)
		var lg := XBattleLogic.new()
		lg.setup(XXmasTrial.troop_id(XXmasTrial.KIND_ROOT, tier), s, XBattleRandom.create("00000000000000f%d" % tier))
		for e in lg.enemies:
			e.hp = 0.0
			e.add_state(1)
		var r := lg.rewards()
		_check("root_no_mount_t%d" % tier, not (r.drops as Array).any(func(d): return d.get("xmas_mount", false)))
		lg.grant(r)
		_check("root_wine_t%d" % tier, XXmas.wine(s) == w0 + int(XXmasRewards.ROOT_WINE[tier]) and lg.victory_texts.any(func(t): return str(t).contains(XXmas.CURRENCY_NAME)), [XXmas.wine(s), w0])
	# 输了不给
	var w1 := XXmas.wine(s)
	var lgl := XBattleLogic.new()
	lgl.setup(XXmasTrial.troop_id(XXmasTrial.KIND_ROOT, 2), s, XBattleRandom.create("00000000000000f9"))
	lgl.end_battle(2)
	_check("root_loss_no_wine", XXmas.wine(s) == w1)


# ---- 六、闸口 ----
func _gates() -> void:
	# 普通西游战斗：不建键、奖励与关掉模块相同（随机流不动）
	var s := _state()
	var lg_a := _logic(s, [FIX_NORMAL, FIX_ENEMY], "00000000000000d1")
	var ra := lg_a.rewards()
	XXmasRewards.ENABLED = false
	var lg_b := XBattleLogic.new()
	lg_b.setup(1, s)
	lg_b.random = XBattleRandom.create("00000000000000d1")
	lg_b.enemies = lg_a.enemies
	var rb := lg_b.rewards()
	XXmasRewards.ENABLED = true
	_check("plain_rewards_identical", JSON.stringify(ra.drops) == JSON.stringify(rb.drops), [ra.drops, rb.drops])
	lg_a.grant(ra)
	_check("plain_no_flags", not XXmas.peek_data(s).has("rewards") and XXmas.wine(s) == 0)
	# 启封档：全部不进
	var tq := Kit.new_game()
	XState.current = tq
	var lg := XBattleLogic.new()
	lg.state = tq
	lg.actors = tq.battle_members()
	lg.random = XBattleRandom.create("00000000000000d2")
	_check("tianqi_mult_1", is_equal_approx(XXmasRewards.drop_mult(lg), 1.0) and is_equal_approx(XXmasRewards.preview_mult(tq), 1.0))
	_check("tianqi_no_mounts", XXmasRewards.battle_drops(lg).is_empty() and XXmasRewards.extra_drops(lg).is_empty() and not XXmasRewards.uplift_on(lg))
	XXmasRewards.commit(lg, {"drops": []})
	_check("tianqi_no_flags", not tq.flags.has(XXmas.FLAG_KEY))
	XState.current = s


# ---- 七、R1：圣诞子流与共享奖励流隔离 ----
## 一场：深渊地图、穿 4 件、首领倒下即发锁着；xmas_on 控制圣诞结算开关。返回共享流取数序列、赐福件数、入包
func _abyss_run(xmas_on: bool, hit_at: int) -> Dictionary:
	var s := _state()
	s.map_id = ABYSS_MAP
	_wear_suit(s, s.battle_members()[0], 4)
	XConfig.set_flag("MOG_TrPopUpBattle_Key", true)
	var lg := XBattleLogic.new()
	lg.setup(1, s)
	var rnd := XBattleRandom.create("00000000000000e8")
	var tape := TapeStream.new()
	tape.domain = "reward"
	tape.hit_at = hit_at
	rnd.reward = tape
	lg.random = rnd
	lg.advance_loot_on_collapse = true
	var e := XEnemy.new().setup(FIX_ENEMY, s.difficulty)
	lg.enemies = [e]
	XXmasRewards.ENABLED = xmas_on
	var gear0 := s.gear.size()
	e.hp = 0.0
	e.add_new_state(1)
	lg.resolve_collapses()
	var locked := lg.drop_lock
	var r := lg.rewards()
	lg.grant(r)
	XXmasRewards.ENABLED = true
	var seq := tape.journal.map(func(j): return [j.ordinal, j.reason, j.event])
	var king_at := -1
	for j in tape.journal:
		if j.reason == "elem_king_drop":
			king_at = int(j.ordinal)
	var xmas_draws := 0
	for k in rnd._xmas:
		xmas_draws += (rnd._xmas[k] as XRandomStream).draws
	return {"seq": seq, "king_at": king_at, "locked": locked, "extra": (r.drops as Array).filter(func(d): return d.get("xmas_extra", false)).size(),
		"king": s.gear.slice(gear0).filter(func(g): return int(g.base) == XElementalKing.ARMOR).size(),
		"shown": (r.drops as Array).filter(func(d): return d.get("elem_king", false)).size(), "xmas_draws": xmas_draws,
		"snap": rnd.snapshot()}


func _abyss_isolation() -> void:
	var orig_popup := XConfig.flag("MOG_TrPopUpBattle_Key")
	var probe := _abyss_run(false, 1 << 30)
	_check("iso_king_drawn", probe.king_at >= 0 and probe.locked, [probe.king_at, probe.locked])
	var off := _abyss_run(false, probe.king_at)
	var on := _abyss_run(true, probe.king_at)
	_check("iso_reward_seq_same", JSON.stringify(off.seq) == JSON.stringify(on.seq) and JSON.stringify(off.seq) == JSON.stringify(probe.seq), [off.seq, on.seq])
	_check("iso_king_same_value", off.king_at == on.king_at and off.king == 1 and on.king == 1 and off.shown == 1 and on.shown == 1, [off.king_at, on.king_at, off.king, on.king, off.shown, on.shown])
	_check("iso_xmas_used_own_stream", on.xmas_draws > 0 and off.xmas_draws == 0 and on.extra > 0, [on.xmas_draws, off.xmas_draws, on.extra])
	_check("iso_snapshot_xmas_key", not off.snap.has("xmas") and on.snap.has("xmas"), on.snap.keys())
	# 快照往返（真流；上面的共用奖励流是替身，不能还原）：圣诞子流的种子、状态、取数都带回来，接着取数与原流相同
	var real := XBattleRandom.create("00000000000000e9")
	real.xmas_for("xmas_uplift").next_float("xmas_uplift", "a")
	var back := XBattleRandom.restore(real.snapshot())
	_check("iso_snapshot_roundtrip", back != null and JSON.stringify(back.snapshot()) == JSON.stringify(real.snapshot())
		and back.xmas_for("xmas_uplift").next_float("xmas_uplift", "b") == real.xmas_for("xmas_uplift").next_float("xmas_uplift", "b"))
	_check("iso_seed_derived", XBattleRandom.create("00000000000000e9").xmas_for("xmas_uplift").next_float("xmas_uplift", "a") == real.xmas_for("xmas_uplift").journal[0].value
		and real.reward.draws == 0)
	XConfig.set_flag("MOG_TrPopUpBattle_Key", orig_popup)


# ---- 八、R1 P3-1：正式详情与说明卡的套装行 ----
func _rows_text(rows: Array) -> String:
	return "\n".join(rows.map(func(r): return str(r[0]) if r is Array and not r.is_empty() else str(r)))


func _detail_rows() -> void:
	var s := _state()
	var hat := XXmasGear.create(s, "armor", XXmas.ARMOR_HAT)
	var det := _rows_text(XHelpCard.detail_rows(hat, 400.0))
	var card := _rows_text(XHelpCard.content(hat))
	var want := XXmasRewards.suit_lines(XXmasRewards.SUIT_ID).map(func(r): return "（%d 件）" % int(r.req))
	_check("detail_rows_suit_lines", want.all(func(w): return det.contains(w)) and det.contains("额外判定") and det.contains("品质提升"), det)
	_check("card_suit_lines", want.all(func(w): return card.contains(w)) and card.contains("额外判定") and card.contains("品质提升"), card)
	_check("detail_rows_order_2_4_6", det.find("（2 件）") < det.find("（4 件）") and det.find("（4 件）") < det.find("（6 件）"), det)
	_check("detail_rows_once", det.count("额外判定") == 1 and card.count("额外判定") == 1, [det.count("额外判定"), card.count("额外判定")])
	var plain: Dictionary = XDB.rec("Armors", ARMOR_EPIC)
	_check("non_suit_note_untouched", JSON.stringify(XXmasRewards.suit_note_view(plain)) == JSON.stringify(plain))
