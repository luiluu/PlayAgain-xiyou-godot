extends Node
## T961 虚空、混沌、空间高阶转换书掉落重制专项验收：
## 1. 真实战斗胜利入口断言（9 层不出、10 层能出、同层第二次不出、替身同层不出、牢妲/鸿钧/普通首领/深渊首领不出、寻常到九死不出、一次最多一本）
## 2. 表驱动验证（改 elements_table.json 内存表立即生效，不写死层数与几率）
## 3. 随机流隔离（不改变其他掉落）、读档重打不能刷、存读档计数不丢不重
## 4. 西游档同种子零差异
## 5. 大厅文字与物品说明核验（符合新规则、不写几率）
## 6. 炼狱／证道常规队与满掉率队各 1000 趟到 30 层量数 + 改前对照

const BOOK_IDS := [3103, 3104, 3105]
const TROOP_F9 := 67        # 9 层守层者：退魔骑士
const TROOP_F10 := 69       # 10 层守层者：灵狼祭祀
const TROOP_F11 := 109      # 11 层守层者：诺萨
const TROOP_F12 := 110      # 12 层守层者：奥法师·莉莎
const TROOP_F13 := 111      # 13 层守层者：圣骑士·瑟伦
const TROOP_F13_ALT := 748  # 13 层替身守层者：求道者
const TROOP_F30 := 466      # 30 层守层者：玉皇大帝
const TROOP_F33 := 469      # 33 层守层者：鸿蒙老祖（亦被 34 层鸿钧借用）
const TROOP_NORMAL_BOSS := 60   # 普通首领：缝合狼人
const TROOP_ABYSS_BOSS := 150   # 深渊首领（Map 38）：【被封印者】黝石巨人

var results: Array = []


class _LiteLogic extends RefCounted:
	var state: XState
	var troop_id: int
	var enemies: Array
	var random: XBattleRandom


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _tq_state(diff := "lianyu", orb_seed_val := 20261226) -> XState:
	var w := XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id))
	var lineup := [w[0], w[1], w[2], w[3], w[5]]
	var s := XTianqi.start_new_game(3, diff, lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.orb_seed = orb_seed_val
	s.map_id = 10  # 非大厅地图
	XState.current = s
	for id in lineup:
		s.actor(id).recover_all()
	return s


func _make_max_drop_party(s: XState) -> void:
	for a in s.battle_members():
		var eq: Dictionary = XGear.create("Weapons", 1, s)
		eq["tianqi_affixes"] = [{"key": "drop_rate", "value": 1500.0}]
		s.register_gear(eq, "t961_max_drop")
		a.equips[0] = eq
		a.refresh_passive()


func _west_state(orb_seed_val := 20261226) -> XState:
	var s := XState.new_game_blank()
	s.difficulty = 3
	s.orb_seed = orb_seed_val
	s.add_actor(1)
	s.map_id = 10
	XState.current = s
	return s


func _win_battle(s: XState, troop_id: int, battle_rng: XBattleRandom = null) -> Dictionary:
	XState.current = s
	var lg := XBattleLogic.new()
	lg.setup(troop_id, s, battle_rng)
	for e in lg.enemies:
		e.hp = 0.0
	var r := lg.rewards()
	lg.grant(r)
	lg.end_battle(0)
	return {"logic": lg, "rewards": r}


func _book_total(s: XState) -> int:
	return s.item_count(3103) + s.item_count(3104) + s.item_count(3105)


func _find_f10_hit_seed(diff := "lianyu") -> int:
	for candidate in range(1, 500):
		var s := _tq_state(diff, candidate)
		var rng := XTianqiRandom.battle_random(s, TROOP_F10)
		var val := rng.reward_for("elem_book").next_float("tianqi_elem_book", "battle")
		if val < XTianqiElements.higher_drop_chance(diff):
			return candidate
	return -1


func _find_f10_miss_seed(diff := "lianyu") -> int:
	for candidate in range(1, 500):
		var s := _tq_state(diff, candidate)
		var rng := XTianqiRandom.battle_random(s, TROOP_F10)
		var val := rng.reward_for("elem_book").next_float("tianqi_elem_book", "battle")
		if val >= XTianqiElements.higher_drop_chance(diff):
			return candidate
	return -1


func _run() -> void:
	_test_real_victory_gates()
	_test_max_one_and_table_driven()
	_test_random_isolation_and_save_reload()
	_test_west_zero_diff()
	_test_wording()
	_test_monte_carlo_1000()
	XState.current = null
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL:%s -> %s" % [r.name, str(r.detail)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


func _test_real_victory_gates() -> void:
	var hit_seed := _find_f10_hit_seed("lianyu")
	_check("found_real_f10_hit_seed", hit_seed > 0, hit_seed)

	# 1. 9 层守层者不出，且不污染 book_floors
	var s9 := _tq_state("lianyu", hit_seed)
	var prev_chance: float = float(XTianqiElements.data().conversion_books.higher_drop.chances["lianyu"])
	XTianqiElements.data().conversion_books.higher_drop.chances["lianyu"] = 1.0
	var w9 := _win_battle(s9, TROOP_F9)
	_check("real_f9_no_drop", _book_total(s9) == 0 and not XTianqiElements.store(s9).book_floors.has("9") and not (w9.logic.victory_texts as Array).any(func(t): return str(t).contains("高阶元素转换书")),
		[_book_total(s9), XTianqiElements.store(s9).book_floors])
	XTianqiElements.data().conversion_books.higher_drop.chances["lianyu"] = prev_chance

	# 2. 10 层守层者真实胜利入口能出（不改表几率，用真实命中种子）
	var s10 := _tq_state("lianyu", hit_seed)
	var w10 := _win_battle(s10, TROOP_F10)
	var cnt10 := _book_total(s10)
	_check("real_f10_can_drop_one",
		cnt10 == 1 and bool(XTianqiElements.store(s10).book_floors.get("10", false))
		and (w10.logic.victory_texts as Array).any(func(t): return str(t).contains("高阶元素转换书")),
		[cnt10, XTianqiElements.store(s10).book_floors, w10.logic.victory_texts])

	# 3. 同层第二次不出（即使把几率改成 1.0）
	XTianqiElements.data().conversion_books.higher_drop.chances["lianyu"] = 1.0
	var w10_again := _win_battle(s10, TROOP_F10)
	_check("real_same_floor_second_no_drop",
		_book_total(s10) == 1 and not (w10_again.logic.victory_texts as Array).any(func(t): return str(t).contains("高阶元素转换书")),
		[_book_total(s10), w10_again.logic.victory_texts])

	# 4. 13 层替身守层者与正身共用层号：替身出 1 本后正身不再出
	var s13 := _tq_state("lianyu", hit_seed)
	_win_battle(s13, TROOP_F13_ALT)
	var after_alt := _book_total(s13)
	_win_battle(s13, TROOP_F13)
	_check("real_standin_shares_floor_once", after_alt == 1 and _book_total(s13) == 1, [after_alt, _book_total(s13)])

	# 5. 大厅牢妲再挑战（Map 4, troop 466）不出
	var s_laoda := _tq_state("lianyu", hit_seed)
	s_laoda.map_id = XTianqiTrim.HALL_MAP
	_win_battle(s_laoda, TROOP_F30)
	_check("real_laoda_rechallenge_no_drop", _book_total(s_laoda) == 0 and not XTianqiElements.store(s_laoda).book_floors.has("30"), _book_total(s_laoda))

	# 6. 34 层鸿钧（借 469 敌群）不出，且不占 33 层资格
	var s_hj := _tq_state("lianyu", hit_seed)
	s_hj.flags.tianqi["line"] = "war"
	var prep_hj := XTianqiSummit.prepare_hongjun(s_hj)
	_win_battle(s_hj, TROOP_F33)
	_check("real_hongjun_no_drop", prep_hj and _book_total(s_hj) == 0 and not XTianqiElements.store(s_hj).book_floors.has("33"), [prep_hj, _book_total(s_hj)])

	# 7. 普通首领不出
	var s_nb := _tq_state("lianyu", hit_seed)
	_win_battle(s_nb, TROOP_NORMAL_BOSS)
	_check("real_normal_boss_no_drop", _book_total(s_nb) == 0, _book_total(s_nb))

	# 8. 深渊首领不出
	var s_ab := _tq_state("lianyu", hit_seed)
	s_ab.map_id = 38
	_win_battle(s_ab, TROOP_ABYSS_BOSS)
	_check("real_abyss_boss_no_drop", _book_total(s_ab) == 0, _book_total(s_ab))

	# 9. 寻常、艰险、九死打 10～30 层守层者全不出
	var low_ok := true
	for diff in ["xunchang", "jianxian", "jiusi"]:
		var sl := _tq_state(diff, hit_seed)
		for tid in [TROOP_F10, TROOP_F13, TROOP_F30]:
			_win_battle(sl, tid)
		if _book_total(sl) != 0:
			low_ok = false
	_check("real_xunchang_to_jiusi_no_drop", low_ok)

	XTianqiElements.reload_table()


func _test_max_one_and_table_driven() -> void:
	# 1. 一次最多出一本，从尚未获得的书中随机；三本一档仍各只出一次
	XTianqiElements.reload_table()
	XTianqiElements.data().conversion_books.higher_drop.chances["lianyu"] = 1.0
	var s := _tq_state("lianyu", 9001)
	_win_battle(s, TROOP_F10)
	var c1 := _book_total(s)
	_win_battle(s, TROOP_F11)
	var c2 := _book_total(s)
	_win_battle(s, TROOP_F12)
	var c3 := _book_total(s)
	_win_battle(s, TROOP_F13)
	var c4 := _book_total(s)
	_check("real_max_one_per_win_and_all_three_unique",
		c1 == 1 and c2 == 2 and c3 == 3 and c4 == 3
		and s.item_count(3103) == 1 and s.item_count(3104) == 1 and s.item_count(3105) == 1,
		[c1, c2, c3, c4, s.item_count(3103), s.item_count(3104), s.item_count(3105)])

	# 2. 改表 min_floor=12 立即生效（代码不写死层数）
	XTianqiElements.data().conversion_books.higher_drop["min_floor"] = 12
	var s_tbl := _tq_state("lianyu", 9002)
	_win_battle(s_tbl, TROOP_F10)
	_win_battle(s_tbl, TROOP_F11)
	var before_12 := _book_total(s_tbl)
	_win_battle(s_tbl, TROOP_F12)
	var at_12 := _book_total(s_tbl)
	_check("table_driven_min_floor_and_chance", before_12 == 0 and at_12 == 1, [before_12, at_12])

	XTianqiElements.reload_table()
	_check("table_values_restored",
		XTianqiElements.higher_drop_min_floor() == 10
		and is_equal_approx(XTianqiElements.higher_drop_chance("lianyu"), 0.05)
		and is_equal_approx(XTianqiElements.higher_drop_chance("zhengdao"), 0.075),
		[XTianqiElements.higher_drop_min_floor(), XTianqiElements.higher_drop_chance("lianyu"), XTianqiElements.higher_drop_chance("zhengdao")])


func _test_random_isolation_and_save_reload() -> void:
	var hit_seed := _find_f10_hit_seed("lianyu")
	var miss_seed := _find_f10_miss_seed("lianyu")
	_check("found_real_f10_miss_seed", miss_seed > 0, miss_seed)

	# 1. 读档重打不能刷（命中种子与未命中种子各自 S/L 前后逐位一致）
	var sl_ok := true
	for sd in [hit_seed, miss_seed]:
		var s0 := _tq_state("lianyu", sd)
		var snap := JSON.stringify(s0.to_dict())
		var s_a := XState.from_dict(JSON.parse_string(snap))
		var s_b := XState.from_dict(JSON.parse_string(snap))
		_win_battle(s_a, TROOP_F10)
		_win_battle(s_b, TROOP_F10)
		var books_a := [s_a.item_count(3103), s_a.item_count(3104), s_a.item_count(3105)]
		var books_b := [s_b.item_count(3103), s_b.item_count(3104), s_b.item_count(3105)]
		if books_a != books_b:
			sl_ok = false
	_check("save_load_cannot_reroll_books", sl_ok)

	# 2. 别的掉落结果不能跟着变（用命中种子对比 SKILL_SHIFTS 开/关时的常规奖励与非转换书物品/装备）
	var base_s := _tq_state("lianyu", hit_seed)
	var base_snap := JSON.stringify(base_s.to_dict())
	var s_on := XState.from_dict(JSON.parse_string(base_snap))
	XTianqiElements.SKILL_SHIFTS = true
	var w_on := _win_battle(s_on, TROOP_F10)
	var s_off := XState.from_dict(JSON.parse_string(base_snap))
	XTianqiElements.SKILL_SHIFTS = false
	var w_off := _win_battle(s_off, TROOP_F10)
	XTianqiElements.SKILL_SHIFTS = true
	_check("other_drops_unchanged_when_book_drops",
		_book_total(s_on) == 1 and _book_total(s_off) == 0
		and int(w_on.rewards.gold) == int(w_off.rewards.gold)
		and int(w_on.rewards.exp) == int(w_off.rewards.exp)
		and JSON.stringify(w_on.rewards.drops) == JSON.stringify(w_off.rewards.drops)
		and JSON.stringify(s_on.gear) == JSON.stringify(s_off.gear),
		[_book_total(s_on), _book_total(s_off), w_on.rewards.gold, w_off.rewards.gold])

	# 3. 存读档后计数不丢不重
	XTianqiElements.data().conversion_books.higher_drop.chances["lianyu"] = 1.0
	var sr := _tq_state("lianyu", hit_seed)
	_win_battle(sr, TROOP_F10)  # 得第 1 本，记 floor 10
	XTianqiElements.data().conversion_books.higher_drop.chances["lianyu"] = 0.000001
	_win_battle(sr, TROOP_F11)  # 正常进入判定但未中，记 floor 11
	var saved_json := JSON.stringify(sr.to_dict())
	var reloaded := XState.from_dict(JSON.parse_string(saved_json))
	var el_rt: Dictionary = XTianqiElements.store(reloaded)
	var keep_ok: bool = bool(el_rt.book_floors.get("10", false)) and bool(el_rt.book_floors.get("11", false)) and (el_rt.dropped_books as Dictionary).size() == 1
	XTianqiElements.data().conversion_books.higher_drop.chances["lianyu"] = 1.0
	_win_battle(reloaded, TROOP_F10)  # 已打层：不出
	_win_battle(reloaded, TROOP_F11)  # 已打层（上次没中）：也不出
	var after_rehit := _book_total(reloaded)
	_win_battle(reloaded, TROOP_F12)  # 新层：出第 2 本，且与第 1 本不同
	var after_f12 := _book_total(reloaded)
	var unique_two := (reloaded.item_count(3103) <= 1 and reloaded.item_count(3104) <= 1 and reloaded.item_count(3105) <= 1)
	_check("save_reload_counts_no_loss_no_dup",
		keep_ok and after_rehit == 1 and after_f12 == 2 and unique_two and el_rt.dropped_books.size() == 2,
		[keep_ok, after_rehit, after_f12, el_rt.book_floors, el_rt.dropped_books])
	XTianqiElements.reload_table()


func _test_west_zero_diff() -> void:
	var seed_hex := "0123456789abcdef"
	var w1 := _west_state(77777)
	var w2 := _west_state(77777)
	XTianqiElements.SKILL_SHIFTS = true
	var r1 := _win_battle(w1, TROOP_F10, XBattleRandom.create(seed_hex, 1))
	XTianqiElements.SKILL_SHIFTS = false
	var r2 := _win_battle(w2, TROOP_F10, XBattleRandom.create(seed_hex, 1))
	XTianqiElements.SKILL_SHIFTS = true
	_check("west_save_same_seed_zero_diff",
		not w1.flags.has("tianqi") and not w2.flags.has("tianqi")
		and _book_total(w1) == 0 and _book_total(w2) == 0
		and JSON.stringify(r1.rewards) == JSON.stringify(r2.rewards)
		and JSON.stringify(r1.logic.victory_texts) == JSON.stringify(r2.logic.victory_texts)
		and JSON.stringify(r1.logic.random.snapshot()) == JSON.stringify(r2.logic.random.snapshot())
		and JSON.stringify(w1.to_dict()) == JSON.stringify(w2.to_dict()))


func _test_wording() -> void:
	var s := _tq_state("lianyu", 1)
	var item_ok := true
	for iid in BOOK_IDS:
		var note := str(XDB.rec("Items", iid).get("note", ""))
		if not note.contains("10 层起首次击败守层者掉落") or note.contains("%"):
			item_ok = false
	_check("item_desc_updated_no_rate", item_ok)

	var hall_msg := XTianqiHallText.rewrite_message(s, 4, 71, {
		"face": "", "index": 0,
		"lines": ["元素增伤、克制、抗性"],
	})
	var hall_line := "\n".join(hall_msg.lines)
	_check("hall_text_updated_no_rate",
		hall_line.contains("10层起首次击败守层者时掉落") and not hall_line.contains("%"),
		hall_line)


func _run_sim_1000(diff: String, max_drop: bool, runs := 1000) -> Dictionary:
	var s := _tq_state(diff, 1)
	if max_drop:
		_make_max_drop_party(s)
	var pmult := XTianqiDrop.party_mult(s)
	var dummy_enemy := XEnemy.new()
	dummy_enemy.setup(1, 3)
	var total_books := 0
	var all3_count := 0
	var first_floors := []
	var dist := [0, 0, 0, 0]
	for run_idx in range(runs):
		s.orb_seed = 100000 + run_idx
		s.flags.tianqi.erase("elements")
		s.flags.tianqi.erase("rng")
		for iid in BOOK_IDS:
			s.items.erase(str(iid))
			s.items.erase(iid)
		var first_fl := 0
		for fl in range(10, 31):
			var tid := int(XGuardianRework.TROOPS[fl])
			var lg := _LiteLogic.new()
			lg.state = s
			lg.troop_id = tid
			lg.enemies = [dummy_enemy]
			lg.random = XTianqiRandom.battle_random(s, tid)
			XTianqiRandom.note_battle(s, lg.random)
			var tx := XTianqiElements.grant_higher_books(lg)
			if not tx.is_empty() and first_fl == 0:
				first_fl = fl
		var got := _book_total(s)
		total_books += got
		dist[mini(got, 3)] += 1
		if got == 3:
			all3_count += 1
		if first_fl > 0:
			first_floors.append(first_fl)
	first_floors.sort()
	var med_first: int = int(first_floors[first_floors.size() / 2]) if not first_floors.is_empty() else 0
	return {
		"diff": diff,
		"max_drop": max_drop,
		"party_mult": snappedf(pmult, 0.001),
		"runs": runs,
		"avg_books": snappedf(float(total_books) / float(runs), 0.001),
		"median_first_floor": med_first,
		"hit_runs": first_floors.size(),
		"all3_pct": snappedf(float(all3_count) * 100.0 / float(runs), 0.1),
		"dist": dist,
	}


func _run_old_baseline_1000(party_mult_val: float, runs := 1000) -> Dictionary:
	# 改前逻辑对照（1~30 层守层者，三本各判各的，起手 5%、每空一次 +5%、乘全队掉率）
	var rng := XRandomStream.create(XRandomStream.derive("t961_old_baseline", str(party_mult_val)), "sim")
	var all3_floors := []
	var first_floors := []
	var total_books := 0
	for _r in range(runs):
		var got := [false, false, false]
		var fails := [0, 0, 0]
		var f_first := 0
		var f_all3 := 0
		for fl in range(1, 31):
			for i in range(3):
				if got[i]:
					continue
				var ch := clampf((0.05 + 0.05 * float(fails[i])) * party_mult_val, 0.0, 1.0)
				if rng.next_float("old_book") < ch:
					got[i] = true
					if f_first == 0:
						f_first = fl
				else:
					fails[i] += 1
			if f_all3 == 0 and got[0] and got[1] and got[2]:
				f_all3 = fl
		var cnt := (1 if got[0] else 0) + (1 if got[1] else 0) + (1 if got[2] else 0)
		total_books += cnt
		if f_first > 0:
			first_floors.append(f_first)
		if f_all3 > 0:
			all3_floors.append(f_all3)
	first_floors.sort()
	all3_floors.sort()
	return {
		"party_mult": party_mult_val,
		"runs": runs,
		"avg_books": snappedf(float(total_books) / float(runs), 0.001),
		"median_first_floor": first_floors[first_floors.size() / 2] if not first_floors.is_empty() else 0,
		"median_all3_floor": all3_floors[all3_floors.size() / 2] if not all3_floors.is_empty() else 0,
		"all3_pct": snappedf(float(all3_floors.size()) * 100.0 / float(runs), 0.1),
	}


func _test_monte_carlo_1000() -> void:
	# 确认 _LiteLogic 与真实 XBattleLogic 对同种子结果完全一致
	var hit_seed := _find_f10_hit_seed("lianyu")
	var s_real := _tq_state("lianyu", hit_seed)
	var s_lite := _tq_state("lianyu", hit_seed)
	_win_battle(s_real, TROOP_F10)
	var lg := _LiteLogic.new()
	var de := XEnemy.new()
	de.setup(1, 3)
	lg.state = s_lite
	lg.troop_id = TROOP_F10
	lg.enemies = [de]
	lg.random = XTianqiRandom.battle_random(s_lite, TROOP_F10)
	XTianqiRandom.note_battle(s_lite, lg.random)
	XTianqiElements.grant_higher_books(lg)
	_check("lite_matches_real_battle_entry",
		[s_real.item_count(3103), s_real.item_count(3104), s_real.item_count(3105)]
		== [s_lite.item_count(3103), s_lite.item_count(3104), s_lite.item_count(3105)])

	var r_ly := _run_sim_1000("lianyu", false, 1000)
	var r_ly_max := _run_sim_1000("lianyu", true, 1000)
	var r_zd := _run_sim_1000("zhengdao", false, 1000)
	var r_zd_max := _run_sim_1000("zhengdao", true, 1000)
	var old_1x := _run_old_baseline_1000(1.0, 1000)
	var old_max := _run_old_baseline_1000(1.95, 1000)
	print("SIM_LIANYU_BASE=%s" % JSON.stringify(r_ly))
	print("SIM_LIANYU_MAXDROP=%s" % JSON.stringify(r_ly_max))
	print("SIM_ZHENGDAO_BASE=%s" % JSON.stringify(r_zd))
	print("SIM_ZHENGDAO_MAXDROP=%s" % JSON.stringify(r_zd_max))
	print("SIM_OLD_1X=%s" % JSON.stringify(old_1x))
	print("SIM_OLD_MAXDROP=%s" % JSON.stringify(old_max))

	_check("max_drop_party_reaches_cap",
		is_equal_approx(float(r_ly_max.party_mult), 1.95) and is_equal_approx(float(r_zd_max.party_mult), 1.95),
		[r_ly_max.party_mult, r_zd_max.party_mult])
	_check("sim_lianyu_target_approx_1",
		float(r_ly.avg_books) >= 0.90 and float(r_ly.avg_books) <= 1.15
		and float(r_ly_max.avg_books) >= 0.90 and float(r_ly_max.avg_books) <= 1.15
		and is_equal_approx(float(r_ly.avg_books), float(r_ly_max.avg_books)),
		[r_ly.avg_books, r_ly_max.avg_books])
	_check("sim_zhengdao_target_approx_1_5",
		float(r_zd.avg_books) >= 1.35 and float(r_zd.avg_books) <= 1.65
		and float(r_zd_max.avg_books) >= 1.35 and float(r_zd_max.avg_books) <= 1.65
		and is_equal_approx(float(r_zd.avg_books), float(r_zd_max.avg_books)),
		[r_zd.avg_books, r_zd_max.avg_books])
