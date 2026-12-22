extends Node
## 天启篇掉落重构第一期（XTianqiDrop）：
## 一、掉率加成：原值落档、技能重构定过的照它的值、相加后递减、寻宝猎人 +30、原版档不受影响。
## 二、难度倍率五档。
## 三、通用掉落：门槛档跟层走、品质权重、件数（第 1 层翻倍）、只管 1～30 层、挑出来的装备品质和等级对、不出专属和删除栏位。
## 四、怪物表：精良及以下的装备不掷，史诗以上和材料照掷；倍率不再有 ×5。
## 六、低档稀有装备（T099）：光明独角兽、嘶风逐日驹这类原版稀有的 1 级坐骑不进通用池、不当重抽替补，原怪物表照原表 × 底率掉；品质照原版显示「普通」。
## 五、开关：ENABLED／GENERIC／BONUS／DIFFICULTY 各自回退。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var kit: Kit


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	kit = Kit.new("xiyou_tianqi_drop")
	_bonus()
	_difficulty()
	_generic()
	_table_rows()
	_battle()
	_signature()
	_guardian_and_dungeon()
	_guardian_orb()
	_filter_and_book()
	_rare_gear()
	_switches()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _tianqi_state(diff := "xunchang") -> XState:
	return Kit.new_game(diff)


func _near(a: float, b: float, eps := 0.001) -> bool:
	return absf(a - b) < eps


func _bonus() -> void:
	var s := _tianqi_state()
	_check("tier_steps", [3.0, 15.0, 18.0, 45.0, 50.0, 100.0, 150.0, 300.0, 1000.0].map(XTianqiDrop.tier) == [5.0, 5.0, 10.0, 10.0, 15.0, 15.0, 20.0, 20.0, 30.0],
		[3.0, 15.0, 18.0, 45.0, 50.0, 100.0, 150.0, 300.0, 1000.0].map(XTianqiDrop.tier))
	_check("tier_negative", XTianqiDrop.tier(-28.0) == -10.0 and XTianqiDrop.tier(0.0) == 0.0, XTianqiDrop.tier(-28.0))
	# T830-C1 起分两套数：开着 k＝155 封顶 95，关着回旧曲线 k＝200
	_check("effective_curve_v10", _near(XTianqiDrop.effective(100.0), 60.784, 0.01) and _near(XTianqiDrop.effective(200.0), 87.324, 0.01) and XTianqiDrop.effective(300.0) == 95.0
		and _near(XTianqiDrop.effective(0.0), 0.0) and XTianqiDrop.effective(100000.0) == 95.0, XTianqiDrop.effective(100.0))
	XTianqiDrop.BASE_CURVE_V10 = false
	_check("effective_curve", _near(XTianqiDrop.effective(100.0), 66.667, 0.01) and _near(XTianqiDrop.effective(200.0), 100.0) and _near(XTianqiDrop.effective(300.0), 120.0)
		and _near(XTianqiDrop.effective(0.0), 0.0) and XTianqiDrop.effective(100000.0) < 200.0, XTianqiDrop.effective(100.0))
	XTianqiDrop.BASE_CURVE_V10 = true
	_check("effective_negative", _near(XTianqiDrop.effective(-20.0), -20.0) and _near(XTianqiDrop.effective(-500.0), -90.0), XTianqiDrop.effective(-500.0))
	var a := s.actor(1)
	var base := XTianqiDrop.party_bonus(s, [a])
	a.learn_skill(509)  # 寻宝猎人 10% → 落档 5
	var with_plain := XTianqiDrop.party_bonus(s, [a])
	_check("plain_source_tiered", _near(with_plain - base, 5.0), [base, with_plain])
	_check("rework_value", XTianqiDrop.rework_value(2575) == 10.0 and is_nan(XTianqiDrop.rework_value(509)), XTianqiDrop.rework_value(2575))
	a.learn_skill(2575)  # 敛资：技能重构只对孙权生效；别人学到的还是原值 3% → 落档 5，孙权读到 10% 就照 10
	var with_reworked := XTianqiDrop.party_bonus(s, [a])
	var seen := XActor._num(a.skills().filter(func(k): return int(k.id) == 2575)[0].meta["passiveIRUP"])
	_check("reworked_source_kept", _near(with_reworked - with_plain, 10.0 if seen == 10.0 else 5.0), [with_plain, with_reworked, seen])
	a.learn_skill(5548)  # 普通难度被动：不算
	_check("difficulty_passive_ignored", _near(XTianqiDrop.party_bonus(s, [a]), with_reworked), XTianqiDrop.party_bonus(s, [a]))
	# 通用书开时读重标定额；回退时仍覆盖旧来源的高值封顶。
	var books_enabled := XTianqiGeneralBooks.ENABLED
	XTianqiGeneralBooks.ENABLED = false
	var legacy_before := XTianqiDrop.party_bonus(s, [a])
	a.learn_skill(7198)
	var legacy_after := XTianqiDrop.party_bonus(s, [a])
	XTianqiGeneralBooks.ENABLED = books_enabled
	_check("huge_source_capped", _near(legacy_after - legacy_before, 30.0), legacy_after)
	var value := XTianqiDrop.rework_value(7198)
	_check("general_book_source_kept", not is_nan(value) and _near(XTianqiDrop.party_bonus(s, [a]) - with_reworked, value))
	_check("party_mult_below_three", XTianqiDrop.party_mult(s, [a]) < 3.0 and XTianqiDrop.party_mult(s, [a]) > 1.0, XTianqiDrop.party_mult(s, [a]))
	var old := XState.new_game_blank()
	XState.current = old
	_check("legacy_off", not XTianqiDrop.on(old) and not XTianqiDrop.generic_on(old) and XTianqiDrop.keeps_row(old, 2, 1))


func _difficulty() -> void:
	var got := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"].map(func(k): return XTianqiDrop.difficulty_mult(_tianqi_state(k)))
	_check("difficulty_mults", got == [1.0, 1.1, 1.3, 1.5, 1.8], got)
	var gear := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"].map(func(k): return XTianqiDrop.drop_diff_mult(_tianqi_state(k)))
	_check("difficulty_mults_v10", gear == [1.0, 1.1, 1.18, 1.26, 1.35], gear)


func _generic() -> void:
	var s := _tianqi_state()
	_check("gate_by_floor", [1, 5, 6, 11, 12, 18, 19, 25, 26, 30].map(XTianqiDrop.gate_grade) == [0, 0, 1, 1, 2, 2, 3, 3, 4, 4], [1, 5, 6, 11, 12, 18, 19, 25, 26, 30].map(XTianqiDrop.gate_grade))
	# 品质权重：T830-C2 起 1～25 层为 [28, 57, 12, 3]，关掉回旧 [30, 55, 12, 3]；门槛 2（12 层）时 → 1、2、3、4
	_check("grade_weights_v10", [0.0, 0.27, 0.29, 0.84, 0.86, 0.96, 0.98, 0.999].map(func(r): return XTianqiDrop.roll_grade(12, r)) == [1, 1, 2, 2, 3, 3, 4, 4],
		[0.0, 0.27, 0.29, 0.84, 0.86, 0.96, 0.98, 0.999].map(func(r): return XTianqiDrop.roll_grade(12, r)))
	XTianqiDrop.POOL_AND_SLOT_V10 = false
	_check("grade_weights", [0.0, 0.29, 0.31, 0.84, 0.86, 0.96, 0.98, 0.999].map(func(r): return XTianqiDrop.roll_grade(12, r)) == [1, 1, 2, 2, 3, 3, 4, 4],
		[0.0, 0.29, 0.31, 0.84, 0.86, 0.96, 0.98, 0.999].map(func(r): return XTianqiDrop.roll_grade(12, r)))
	XTianqiDrop.POOL_AND_SLOT_V10 = true
	_check("grade_floor_clamped", XTianqiDrop.roll_grade(1, 0.0) == 0 and XTianqiDrop.roll_grade(1, 0.999) == 2, XTianqiDrop.roll_grade(1, 0.999))
	_check("grade_top_clamped", XTianqiDrop.roll_grade(30, 0.999) == 5 and XTianqiDrop.roll_grade(30, 0.9) == 5, XTianqiDrop.roll_grade(30, 0.999))
	_check("pieces", _near(XTianqiDrop.pieces(s, 2, []), 0.9) and _near(XTianqiDrop.pieces(s, 1, []), 1.8), [XTianqiDrop.pieces(s, 2, []), XTianqiDrop.pieces(s, 1, [])])
	_check("pieces_difficulty_v10", _near(XTianqiDrop.pieces(_tianqi_state("lianyu"), 2, []), 1.134), XTianqiDrop.pieces(XState.current, 2, []))
	XTianqiDrop.BASE_CURVE_V10 = false
	_check("pieces_difficulty", _near(XTianqiDrop.pieces(_tianqi_state("lianyu"), 2, []), 1.35), XTianqiDrop.pieces(XState.current, 2, []))
	XTianqiDrop.BASE_CURVE_V10 = true
	s = _tianqi_state()
	_check("level_by_floor", [1, 5, 7, 10, 29, 30].map(XTianqiDrop.level_of) == [10, 15, 23, 30, 75, 75], [1, 5, 7, 10, 29, 30].map(XTianqiDrop.level_of))
	for g in range(6):
		_check("pool_grade_%d" % g, not XTianqiDrop.pool(g).is_empty(), XTianqiDrop.pool(g).size())
	# 挑出来的：品质对、等级不超过这一层、不是专属、不是删除栏位
	var bad := []
	for floor_no in [1, 6, 12, 19, 26, 30]:
		for i in 40:
			var r := float(i) / 40.0
			var want := XTianqiDrop.roll_grade(floor_no, r)
			var d := XTianqiDrop.pick(s, floor_no, want, [s.actor(1)], 0.9, r)
			if d.is_empty():
				bad.append([floor_no, want, "empty"])
				continue
			var rec := XDB.rec("Weapons" if int(d.kind) == 2 else "Armors", int(d.id))
			if XQuality.grade(rec) > want or int(rec.get("meta", {}).get("req_level", 0)) > XTianqiDrop.level_of(floor_no) \
					or XEquipment._req_actors_re.search(str(rec.get("note", ""))) != null or (int(d.kind) == 3 and XTianqiGear.deleted_armor(int(d.id))) or not d.get("generic", false):
				bad.append([floor_no, want, d])
	_check("picks_valid", bad.is_empty(), bad.slice(0, 5))
	# 一场的件数：0.9 件 → 随机数 0.5 掷中 1 件、0.95 掷中 0 件
	s.map_id = 3  # 二层
	_check("floor_of_map", XTianqiDrop.floor_of(s) == 2, XTianqiDrop.floor_of(s))
	_check("roll_one", XTianqiDrop.roll(s, [], func(): return 0.5).size() == 1, XTianqiDrop.roll(s, [], func(): return 0.5))
	_check("roll_none", XTianqiDrop.roll(s, [], func(): return 0.95).is_empty())
	s.map_id = 148  # 31 层：归七印祭坛
	_check("floor_31_off", XTianqiDrop.floor_of(s) == 0 and XTianqiDrop.roll(s, [], func(): return 0.1).is_empty(), XTianqiDrop.floor_of(s))
	# 期望件数：固定种子掷 4000 场，二层寻常应在 0.9 上下
	s.map_id = 3
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261113
	var total := 0
	var by_grade := {}
	for i in 4000:
		for d in XTianqiDrop.roll(s, [], func(): return rng.randf()):
			total += 1
			var gr := XQuality.grade(XDB.rec("Weapons" if int(d.kind) == 2 else "Armors", int(d.id)))
			by_grade[gr] = int(by_grade.get(gr, 0)) + 1
	_check("mean_pieces", absf(float(total) / 4000.0 - 0.9) < 0.05, float(total) / 4000.0)
	_check("mostly_gate_or_below", float(int(by_grade.get(0, 0))) / float(maxi(1, total)) > 0.8, by_grade)


## T099：Kyo 11-16 炼狱新档第 1 层掉了三只光明独角兽、一只嘶风逐日驹
func _rare_gear() -> void:
	var s := _tianqi_state("lianyu")
	var mounts := [7997, 7998]
	_check("rare_mounts_marked", mounts.all(func(id): return XTianqiDrop.rare_gear(3, id)) and not XTianqiDrop.rare_gear(3, 52) and not XTianqiDrop.rare_gear(3, 53),
		[XTianqiDrop.best_rate(3, 7997), XTianqiDrop.best_rate(3, 7998), XTianqiDrop.best_rate(3, 52)])
	var in_pool := []
	for g in range(6):
		for r in XTianqiDrop.pool(g):
			if int(r[0]) == 3 and mounts.has(int(r[1])):
				in_pool.append([g, r])
	_check("rare_mounts_not_in_generic_pool", in_pool.is_empty(), in_pool)
	# 第 1 层（炼狱、一人队）掷 2000 场，一只都不出；修前约三成是这两只
	s.map_id = 5
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261116
	var hits := 0
	var total := 0
	for i in 2000:
		for d in XTianqiDrop.roll(s, [s.actor(1)], func(): return rng.randf()):
			total += 1
			if int(d.kind) == 3 and mounts.has(int(d.id)):
				hits += 1
	_check("floor1_no_rare_mounts", hits == 0 and total > 2000, [hits, total])
	# 原怪物表那一行照留，按原表 × 底率（1/700 × 0.2），不垫到 0.5%
	_check("rare_row_kept", XTianqiDrop.keeps_row(s, 3, 7997) and XTianqiDrop.keeps_row(s, 3, 7998) and not XTianqiDrop.keeps_row(s, 3, 53))
	_check("rare_row_original_rate", _near(XTianqiDrop.signature_base(3, 7997, 1.0 / 700.0), 0.2 / 700.0, 0.000001), XTianqiDrop.signature_base(3, 7997, 1.0 / 700.0))
	# 删除栏位重抽：和坐骑同组（普通、0～9 级）的替补里也没有它们
	var subs := XTianqiGear.reroll_pool(XDB.rec("Armors", 7997)).filter(func(r): return int(r[0]) == 3 and mounts.has(int(r[1])))
	_check("rare_not_reroll_sub", subs.is_empty() and not XTianqiGear.reroll_pool(XDB.rec("Armors", 7997)).is_empty(), subs)
	# 品质显示（T112，D160）：天启篇的低档稀有坐骑显示不朽，数据与逻辑品质不动
	_rare_show(s)
	# 回退：RARE_KEEP 关掉回旧池（C2 开着时 is_pool_rare 仍拦 <0.002，关掉 C2 后回到旧池）
	XTianqiDrop.RARE_KEEP = false
	var c2_still_out: bool = not XTianqiDrop.pool(0).any(func(r): return int(r[0]) == 3 and int(r[1]) == 7997)
	XTianqiDrop.POOL_AND_SLOT_V10 = false
	var back: bool = XTianqiDrop.pool(0).any(func(r): return int(r[0]) == 3 and int(r[1]) == 7997) and not XTianqiDrop.keeps_row(s, 3, 7997)
	XTianqiDrop.POOL_AND_SLOT_V10 = true
	XTianqiDrop.RARE_KEEP = true
	_check("rare_switch_off_restores", back and c2_still_out, [back, c2_still_out])


## T112：光明独角兽、嘶风逐日驹、白马·洪荒（rare_gear 且坐骑栏）在天启篇显示「不朽」；西游档、别的坐骑、属性、逻辑品质都不变
func _rare_show(s: XState) -> void:
	var shown := [7997, 7998, 4483]
	var cfg: Dictionary = XQuality.config()
	var gold := str(cfg.colors[5])
	var recs := shown.map(func(id): return XDB.rec("Armors", id))
	var before := recs.map(func(r): return JSON.stringify(r))
	# 全表扫坐骑栏：受影响的正好这三匹（口径变了要回来改交付单）
	var hit := []
	for r in XDB.table("Armors"):
		if r is Dictionary and XQuality.rare_mount(r):
			hit.append(int(r.id))
	hit.sort()
	_check("show_affected_exact", hit == [4483, 7997, 7998], hit)
	_check("show_names_tianqi", recs.all(func(r): return XQuality.grade_name(r) == "不朽" and XQuality.label(r, "armor") == "不朽"),
		recs.map(func(r): return XQuality.label(r, "armor")))
	_check("show_color_tianqi", recs.all(func(r): return XQuality.color_text(r) == gold and XQuality.list_color(r) == XQuality.parse_rgba(gold)),
		recs.map(func(r): return XQuality.color_text(r)))
	_check("show_window_skin", recs.all(func(r): return XQuality.window_skin(XQuality.show_legacy(r)) == int(cfg.windows[5])), recs.map(func(r): return XQuality.show_legacy(r)))
	# 背包里的实例（kind／base）也一样
	s.gain_gear("armor", 7997, 1)
	var inst: Dictionary = s.gear.back()
	_check("show_bag_instance", int(inst.get("base", 0)) == 7997 and XQuality.grade_name(inst) == "不朽" and XQuality.color_text(inst) == gold, [inst.get("base"), XQuality.grade_name(inst)])
	# 逻辑品质、属性数据不动：旧档 1、七档 0（普通）；记录原样；掉落门槛仍按它
	_check("show_logic_grade_unchanged", recs.all(func(r): return XQuality.legacy(r) == 1 and XQuality.grade(r) == 0), recs.map(func(r): return XQuality.grade(r)))
	_check("show_stats_unchanged", recs.map(func(r): return JSON.stringify(r)) == before)
	_check("show_not_other_mounts", XQuality.grade_name(XDB.rec("Armors", 4472)) == "普通" and XQuality.grade_name(XDB.rec("Armors", 4473)) == "不朽"
		and XQuality.grade_name(XDB.rec("Armors", 53)) == XQuality.grade_name(XDB.rec("Armors", 53)) and not XQuality.rare_mount(XDB.rec("Armors", 53)))
	# 西游档（没开天启篇规则）显示照数据：普通，颜色也是普通色
	var tq := XState.current
	XState.current = XState.new()
	_check("show_xiyou_unchanged", recs.all(func(r): return XQuality.grade_name(r) == "普通" and XQuality.label(r, "armor") == "普通" and XQuality.color_text(r) == str(cfg.colors[0]) and XQuality.show_legacy(r) == 1),
		recs.map(func(r): return XQuality.label(r, "armor")))
	XState.current = tq
	# 回退开关
	XQuality.RARE_SHOW = false
	var off: bool = recs.all(func(r): return XQuality.grade_name(r) == "普通")
	XQuality.RARE_SHOW = true
	_check("show_switch_off_restores", off)


func _table_rows() -> void:
	var s := _tianqi_state()
	var cut := []
	var kept := []
	for t in ["Weapons", "Armors"]:
		for rec in XDB.table(t):
			if rec is Dictionary and str(rec.get("name", "")) != "":
				var k := 2 if t == "Weapons" else 3
				if XQuality.grade(rec) <= 2 and cut.size() < 3 and not XTianqiDrop.keeps_row(s, k, int(rec.id)):
					cut.append(int(rec.id))
				if XQuality.grade(rec) >= 3 and kept.size() < 3 and XTianqiDrop.keeps_row(s, k, int(rec.id)):
					kept.append(int(rec.id))
	_check("low_gear_rows_cut", cut.size() == 3, cut)
	_check("high_gear_rows_kept", kept.size() == 3, kept)
	_check("item_rows_kept", XTianqiDrop.keeps_row(s, 1, 1))


## 接进战斗：打赢的奖励里带通用掉落（同一场多次问结果一样）；倒下即发的锁着也照发；原版档没有
func _battle() -> void:
	var s := _tianqi_state()
	s.map_id = 5  # 一层：每场 1.8 件，至少 1 件
	var troop := int(XDB.map(5).encounterList[0].troopId)
	var lg := XBattleLogic.new()
	lg.setup(troop, s)
	for e in lg.enemies:
		e.hp = 0
	var first: Array = (lg.rewards().drops as Array).filter(func(d): return d.get("generic", false))
	var again: Array = (lg.rewards().drops as Array).filter(func(d): return d.get("generic", false))
	_check("battle_generic_in_rewards", first.size() >= 1 and first == again, [first, again])
	_check("battle_table_rate", is_equal_approx(XTianqiDrop.table_rate(lg), 0.2 * XTianqiDrop.party_mult(s, XTianqiAffixBattle.members(s))), XTianqiDrop.table_rate(lg))
	var before := s.gear.size()
	lg.drop_lock = true
	lg.grant(lg.rewards())
	_check("battle_generic_granted_when_locked", s.gear.size() - before == first.size(), [before, s.gear.size(), first.size()])
	lg.end_battle(0)
	var old := XState.new_game_blank()
	XState.current = old
	old.map_id = 5
	var lg2 := XBattleLogic.new()
	lg2.setup(troop, old)
	_check("battle_legacy_no_generic", (lg2.rewards().drops as Array).filter(func(d): return d.get("generic", false)).is_empty())
	lg2.end_battle(1)


## 招牌掉落：品质范围、材料概率不变、递增概率的长期平均、存档记账、读档重打结果一样
func _signature() -> void:
	var s := _tianqi_state()
	var by_grade := {}
	for t in ["Weapons", "Armors"]:
		for rec in XDB.table(t):
			if rec is Dictionary and str(rec.get("name", "")) != "" and not by_grade.has(XQuality.grade(rec)):
				by_grade[XQuality.grade(rec)] = [2 if t == "Weapons" else 3, int(rec.id)]
	var got := []
	for g in [3, 4, 5, 6]:
		var k: Array = by_grade[g]
		got.append([XTianqiDrop.signature_base(k[0], k[1], 0.0001), XTianqiDrop.signature_base(k[0], k[1], 0.5), XTianqiDrop.signature_base(k[0], k[1], 1.0)])
	_check("gear_ranges", got == [[0.03, 0.1, 1.0], [0.02, 0.06, 1.0], [0.01, 0.03, 1.0], [0.005, 0.02, 1.0]], got)
	var epic: Array = by_grade[3]
	_check("gear_in_range_kept", _near(XTianqiDrop.signature_base(epic[0], epic[1], 0.05), 0.05))
	_check("item_unchanged", _near(XTianqiDrop.signature_base(1, 1, 0.1), 0.02) and _near(XTianqiDrop.signature_base(1, 1, 1.0), 0.2) and _near(XTianqiDrop.signature_base(1, 1, 0.001), 0.005),
		[XTianqiDrop.signature_base(1, 1, 0.1), XTianqiDrop.signature_base(1, 1, 0.001)])
	# 递增步长：0.25 → 约 0.0847，0.05 → 约 0.0038（Dota 2 的表）
	_check("prd_step", absf(XTianqiDrop.prd_step(0.25) - 0.0847) < 0.001 and absf(XTianqiDrop.prd_step(0.05) - 0.0038) < 0.0002 and XTianqiDrop.prd_step(1.0) == 1.0,
		[XTianqiDrop.prd_step(0.25), XTianqiDrop.prd_step(0.05)])
	_check("chance_grows", XTianqiDrop.signature_chance(0.1, 0) < 0.1 and XTianqiDrop.signature_chance(0.1, 20) > 0.1 and XTianqiDrop.signature_chance(0.1, 1000) == 1.0)
	# 长期平均：10% 掷 6000 次，命中率在 10% 上下；最长连黑不超过步长的倒数
	XTianqiDrop.store(s)["seed"] = 20261113
	var hits := 0
	var streak := 0
	var worst := 0
	for i in 6000:
		if XTianqiDrop.roll_signature(s, "9:2:9", 0.1):
			hits += 1
			streak = 0
		else:
			streak += 1
			worst = maxi(worst, streak)
	_check("prd_mean", absf(float(hits) / 6000.0 - 0.1) < 0.01, float(hits) / 6000.0)
	_check("prd_bounded", worst <= ceili(1.0 / XTianqiDrop.prd_step(0.1)), worst)
	_check("pity_saved", (XTianqiDrop.store(s).pity["9:2:9"] as Array)[1] == 6000 and s.flags.tianqi.drop is Dictionary)
	# 读档重打：同样的账本，同一次掷结果相同
	var snap: Dictionary = s.flags.tianqi.drop.duplicate(true)
	var first := range(30).map(func(_i): return XTianqiDrop.roll_signature(s, "7:3:7", 0.2))
	s.flags.tianqi["drop"] = snap
	var again := range(30).map(func(_i): return XTianqiDrop.roll_signature(s, "7:3:7", 0.2))
	_check("reload_same", first == again and first.has(true) and first.has(false), first)
	_check("fails_view", XTianqiDrop.signature_fails(s, "7:3:7") >= 0 and XTianqiDrop.signature_fails(s, "nope") == 0)
	# 返修 P2：没有掉落账的旧档，首次的种子由存档派生，读同一个档再掷结果一样（不用手设种子）
	var old_s := _tianqi_state()
	old_s.flags.tianqi.erase("drop")
	XState.current = old_s
	kit.save()
	kit.legacy(["drop"])
	var first_rolls := []
	var first_seeds := []
	for _k in 2:
		var ld := kit.reload()
		_check("legacy_no_drop", not ld.flags.tianqi.has("drop"))
		first_rolls.append(range(20).map(func(_i): return XTianqiDrop.roll_signature(ld, "5:3:5", 0.3)))
		first_seeds.append(int(ld.flags.tianqi.drop.seed))
	_check("legacy_reload_same", first_rolls[0] == first_rolls[1] and first_seeds[0] == first_seeds[1] and first_rolls[0].has(true), [first_seeds, first_rolls[0]])
	XTianqiDrop.SEED_FROM_SAVE = false
	var ld_off := kit.reload()
	XTianqiDrop.store(ld_off)
	XTianqiDrop.SEED_FROM_SAVE = true
	_check("legacy_seed_switch", int(ld_off.flags.tianqi.drop.seed) != first_seeds[0], [ld_off.flags.tianqi.drop.seed, first_seeds[0]])
	XState.current = s
	# 返修 P2：必掉也算出了——同一键先累计连败，再 p＝1 必掉，连败清零、总次数推进，回到低概率从 0 起
	var pk := "6:2:6"
	XTianqiDrop.store(s).pity[pk] = [7, 7]
	_check("sure_hit", XTianqiDrop.roll_signature(s, pk, 1.0))
	_check("sure_resets_fails", (XTianqiDrop.store(s).pity[pk] as Array) == [0, 8], XTianqiDrop.store(s).pity[pk])
	var r_low := XTianqiDrop.roll_signature(s, pk, 0.01)
	var row_low: Array = XTianqiDrop.store(s).pity[pk]
	_check("low_after_sure_from_zero", int(row_low[1]) == 9 and int(row_low[0]) == (0 if r_low else 1), row_low)
	_check("sure_no_new_row", XTianqiDrop.roll_signature(s, "nope:1:1", 1.0) and not XTianqiDrop.store(s).pity.has("nope:1:1"))
	XTianqiDrop.PITY_RESET_ON_SURE = false
	XTianqiDrop.store(s).pity[pk] = [5, 5]
	XTianqiDrop.roll_signature(s, pk, 1.0)
	_check("sure_switch_off", (XTianqiDrop.store(s).pity[pk] as Array) == [5, 5])
	XTianqiDrop.PITY_RESET_ON_SURE = true
	# 接进战斗：留下的行带 sig 键、概率不再乘 0.2
	s.map_id = 5
	var lg := XBattleLogic.new()
	lg.setup(int(XDB.map(5).encounterList[0].troopId), s)
	var rows: Array = lg.drop_chances(lg.enemies[0], true)
	_check("rows_have_sig", not rows.is_empty() and rows.all(func(r): return r.has("sig") and float(r.chance) > 0.0 and float(r.chance) <= 1.0), rows)
	XTianqiDrop.SIGNATURE = false
	_check("switch_signature", lg.drop_chances(lg.enemies[0], true).all(func(r): return not r.has("sig")))
	XTianqiDrop.SIGNATURE = true
	lg.end_battle(1)


## 第三期：守层者固定给、副本档位品质上移、商店货不能喂
func _guardian_and_dungeon() -> void:
	var s := _tianqi_state()
	s.set_variable(20, 2)
	var g = XTianqiDrop.guardian_grades(s, 5)  # 敌群 5＝二层守层者；还没过二层 → 首杀
	_check("guardian_first", g is Array and g[0] == 2 and g[1] == [1, 0, 0, 0], g)
	s.set_variable(20, 3)
	_check("guardian_repeat", XTianqiDrop.guardian_grades(s, 5)[1] == [0, 0], XTianqiDrop.guardian_grades(s, 5))
	_check("not_guardian", XTianqiDrop.guardian_grades(s, 1) == null)
	var late := 0
	for t in XZhenqi.GUARDIANS:
		if int(XZhenqi.GUARDIANS[t]) == 29:
			late = int(t)
	s.set_variable(20, 33)
	_check("guardian_late_repeat", late > 0 and (XTianqiDrop.guardian_grades(s, late)[1] as Array).size() == 6, late)
	s.set_variable(20, 2)
	var got: Array = XTianqiDrop.roll(s, [], func(): return 0.5, 5)
	_check("guardian_roll_fixed", got.size() == 4, got)
	# 副本档位：王者档高一档、高两档权重翻倍（12：6 → 24：6，合计 115）
	_check("dungeon_up_outside", XTianqiDrop.dungeon_up(s) == 1.0)
	s.set_variable(XDungeon.VAR_INSIDE, 1)
	s.set_variable(XDungeon.VAR_TIER, 4)
	_check("dungeon_up_king", XTianqiDrop.dungeon_up(s) == 2.0, XTianqiDrop.dungeon_up(s))
	_check("dungeon_grade_shift", XTianqiDrop.roll_grade(12, 0.75, 2.0) == 3 and XTianqiDrop.roll_grade(12, 0.75) == 2 and XTianqiDrop.roll_grade(12, 0.73, 2.0) == 2,
		[XTianqiDrop.roll_grade(12, 0.75, 2.0), XTianqiDrop.roll_grade(12, 0.75)])
	s.set_variable(XDungeon.VAR_INSIDE, 0)
	# 商店货不能喂
	var before := s.gear.size()
	s.gain_gear("weapon", 1, 2)
	XTianqiDrop.mark_bought(s, before + 1)
	_check("bought_marked", not XTianqiDrop.feed_blocked(s, s.gear[before]) and XTianqiDrop.feed_blocked(s, s.gear[before + 1]))
	# 评审 v0.1 第 5 条：法宝喂养预览与实喂同口径，商店货预览也不算
	var fb := XGear.template("armor", 125)
	fb.level = 1.0
	fb.exp = 0.0
	var pv_bought := XFabaoFeed.feed(s, fb, [s.gear[before + 1]], null, true)
	var pv_own := XFabaoFeed.feed(s, fb, [s.gear[before]], null, true)
	_check("review5_preview_skips_bought", int(pv_bought.used) == 0 and pv_bought.skipped.size() == 1 and str(pv_bought.skipped[0].reason) == XFabaoFeed.reason(s, fb, s.gear[before + 1]) and XFabaoFeed.reason(s, fb, s.gear[before + 1]) == "商店购买的装备无法喂入", [pv_bought, XFabaoFeed.reason(s, fb, s.gear[before + 1])])
	_check("review5_preview_keeps_own", int(pv_own.used) == 1 and XFabaoFeed.reason(s, fb, s.gear[before]) == "", [pv_own, XFabaoFeed.reason(s, fb, s.gear[before])])
	XTianqiDrop.NO_FEED_BOUGHT = false
	_check("switch_feed_bought", not XTianqiDrop.feed_blocked(s, s.gear[before + 1]))
	XTianqiDrop.NO_FEED_BOUGHT = true
	var old := XState.new_game_blank()
	XState.current = old
	var ob := old.gear.size()
	old.gain_gear("weapon", 1, 1)
	XTianqiDrop.mark_bought(old, ob)
	_check("legacy_not_marked", not old.gear[ob].has("tq_bought"))


## T673（T013 2I，D331）：1～30 层守层者首胜必给 1 颗神秘珠（与 T236 并发）、各层阶表接 N03、同层含替身防重、旧档已过层读档不补、鉴定存档钉住、西游档零改动与回退开关
func _guardian_orb() -> void:
	var s := _tianqi_state("xunchang")
	XState.current = s
	var raw_orbs: Dictionary = XDB.table("CodexOrbs")
	# 1. 无数值改动：boss_rate、1～30 逐层神秘珠号与权重与 CodexOrbs 完全一致，供 N03 进度标尺直读
	var od: Dictionary = XTianqiDrop.table().get("orb_drop", {})
	_check("orb_table_matches_codex", int(od.get("guardian_first", 0)) == 1
		and is_equal_approx(float(od.get("boss_rate", -1.0)), float(raw_orbs.dropRate))
		and is_equal_approx(float(XOrbs.config().get("dropRate", -1.0)), 0.1), [od.get("guardian_first"), od.get("boss_rate"), raw_orbs.dropRate])
	var tbl := XTianqiDrop.orb_tier_table()
	_check("orb_tier_table_30", tbl.size() == 30 and int(tbl[0].floor) == 1 and int(tbl[29].floor) == 30, tbl.size())
	var band_bad := []
	for f in range(1, 31):
		var b := XTianqiDrop.orb_band(f)
		var cb := XOrbs.band(f)
		var w_a := Array(b.get("weights", [])).map(func(x): return int(x))
		var w_b := Array(cb.get("weights", [])).map(func(x): return int(x))
		if int(b.get("item_id", 0)) != int(cb.get("itemId", -1)) or w_a != w_b:
			band_bad.append([f, b, cb])
	_check("orb_bands_match_codex", band_bad.is_empty(), band_bad.slice(0, 3))
	_check("orb_max_rank_curve", [1, 6, 7, 12, 13, 18, 19, 25, 26, 30, 0, 31].map(XTianqiDrop.orb_max_rank) == [2, 2, 3, 3, 4, 4, 5, 5, 5, 5, 0, 0],
		[1, 6, 7, 12, 13, 18, 19, 25, 26, 30, 0, 31].map(XTianqiDrop.orb_max_rank))
	# 2. 守层者识别（1～30 含替身，排除 31+ 与非守层者）
	_check("orb_guardian_floor_ids", XTianqiDrop.orb_guardian_floor(4) == 1 and XTianqiDrop.orb_guardian_floor(110) == 12
		and XTianqiDrop.orb_guardian_floor(111) == 13 and XTianqiDrop.orb_guardian_floor(466) == 30
		and XTianqiDrop.orb_guardian_floor(748) == 13 and XTianqiDrop.orb_guardian_floor(765) == 30
		and XTianqiDrop.orb_guardian_floor(467) == 0 and XTianqiDrop.orb_guardian_floor(1) == 0)
	# 3. 1～30 层五段各抽代表层首胜必得 1 颗且物品号／阶位范围对（13～30 层与 T236 并发、不受 861～878／挂机屏蔽／drop_lock／难度影响）
	var samples := [
		[1, 4, 3027, 1, 2],
		[12, 110, 3028, 1, 3],
		[13, 111, 3029, 2, 4],
		[20, 456, 3030, 3, 5],
		[30, 466, 3031, 4, 5],
	]
	var sample_bad := []
	for row in samples:
		var fl: int = row[0]
		var tr: int = row[1]
		var oid: int = row[2]
		var rmin: int = row[3]
		var rmax: int = row[4]
		var st := _tianqi_state("zhengdao" if fl >= 20 else "xunchang")
		XState.current = st
		st.set_variable(20, fl)
		if fl >= 13:
			st.set_variable(861 + (fl - 13), 1)  # 即使 861～878 已非 0 也不跳过（D331：与 T236 并发）
		st.hang_up_active = true
		st.hang_up_origin = Vector2i(1, 1)
		st.flags.erase("HangUpProhibited")
		XHangUp.settings(st)["DropShield"] = true
		var lg := XBattleLogic.new()
		lg.setup(tr, st)
		for e in lg.enemies:
			e.hp = 0
		var d1: Array = (lg.rewards().drops as Array).filter(func(d): return d.get("guardian_orb", false))
		var d2: Array = (lg.rewards().drops as Array).filter(func(d): return d.get("guardian_orb", false))
		var pre_claimed := XTianqiDrop.guardian_orb_claimed(st, fl)
		var before_cnt := st.item_count(oid)
		lg.drop_lock = true
		lg.grant(lg.rewards())
		lg.end_battle(0)
		var b := XTianqiDrop.orb_band(fl)
		var rks: Array = b.get("ranks", [0, 0])
		if d1.size() != 1 or int(d1[0].id) != oid or d1 != d2 or pre_claimed \
				or st.item_count(oid) != before_cnt + 1 or not XTianqiDrop.guardian_orb_claimed(st, fl) \
				or int(rks[0]) != rmin or int(rks[1]) != rmax:
			sample_bad.append([fl, tr, d1, pre_claimed, st.item_count(oid), rks])
	_check("orb_first_win_guaranteed_five_bands", sample_bad.is_empty(), sample_bad)
	# 3b. 败／逃不提前记已领；再次真打赢首胜照常必得 1 颗；且得到的神秘珠走 XOrbs.identify 鉴定阶位对、存档钉住（读档不能刷）
	var s_id := _tianqi_state("xunchang")
	XState.current = s_id
	s_id.set_variable(20, 13)
	var lg_lose := XBattleLogic.new()
	lg_lose.setup(111, s_id)
	for e in lg_lose.enemies:
		e.hp = 0
	var _preview_drops: Array = lg_lose.rewards().drops
	lg_lose.end_battle(1)  # 未胜利，不调 grant
	var after_lose_claimed := XTianqiDrop.guardian_orb_claimed(s_id, 13)
	var lg_win := XBattleLogic.new()
	lg_win.setup(111, s_id)
	for e in lg_win.enemies:
		e.hp = 0
	lg_win.grant(lg_win.rewards())
	lg_win.end_battle(0)
	var snap_id: String = JSON.stringify(s_id.to_dict())
	var id_r1 := XOrbs.identify(s_id, 3029, 1)
	var s_id_reload := XState.from_dict(JSON.parse_string(snap_id))
	XState.current = s_id_reload
	var id_r2 := XOrbs.identify(s_id_reload, 3029, 1)
	var out1_id := int(id_r1.outputs[0].id) if bool(id_r1.get("ok", false)) and (id_r1.outputs as Array).size() == 1 else 0
	var out1_rank := int(XOrbs.config().get("items", {}).get(str(out1_id), {}).get("rank", 0))
	_check("orb_lose_no_claim_and_identify_pinned", not after_lose_claimed and XTianqiDrop.guardian_orb_claimed(s_id, 13)
		and bool(id_r1.get("ok", false)) and bool(id_r2.get("ok", false))
		and out1_rank >= 2 and out1_rank <= 4 and id_r1.outputs == id_r2.outputs, [after_lose_claimed, id_r1, id_r2, out1_rank])
	# 3c. 背包满（9999）进宝珠坊暂存箱 orb_state.inbox 并记已领
	XState.current = s
	s.set_variable(20, 1)
	s.items[3027] = XOrbs.MAX_ITEMS
	var inbox_before := int(s.orb_state.inbox.get("3027", 0))
	var lg_ov := XBattleLogic.new()
	lg_ov.setup(4, s)
	for e in lg_ov.enemies:
		e.hp = 0
	var ov_drops: Array = (lg_ov.rewards().drops as Array).filter(func(d): return d.get("guardian_orb", false))
	lg_ov.grant(lg_ov.rewards())
	lg_ov.end_battle(0)
	_check("orb_overflow_to_inbox", ov_drops.is_empty() and int(s.orb_state.inbox.get("3027", 0)) == inbox_before + 1
		and XTianqiDrop.guardian_orb_claimed(s, 1), [ov_drops, s.orb_state.inbox])
	s.items.erase(3027)
	# 4. 同一层防重（含替身页，且存读档后 float/int 兼容仍防重）
	# 4a. 先打 13 层正身 111 赢后（即使 var20 仍是 13），再打正身 111 或替身 748／798（含存读档往返）绝不给第二颗
	var s_dup := _tianqi_state("xunchang")
	XState.current = s_dup
	s_dup.set_variable(20, 13)
	var lg13_a := XBattleLogic.new()
	lg13_a.setup(111, s_dup)
	for e in lg13_a.enemies:
		e.hp = 0
	lg13_a.grant(lg13_a.rewards())
	lg13_a.end_battle(0)
	var pv13_same := XTianqiDrop.preview_guardian_orb(s_dup, 111)
	var pv13_si := XTianqiDrop.preview_guardian_orb(s_dup, 748)
	var pv13_si2 := XTianqiDrop.preview_guardian_orb(s_dup, 798)
	var s_dup_reload := XState.from_dict(JSON.parse_string(JSON.stringify(s_dup.to_dict())))
	XState.current = s_dup_reload
	var cnt_before_si := s_dup_reload.item_count(3029)
	var lg13_si := XBattleLogic.new()
	lg13_si.setup(748, s_dup_reload)
	for e in lg13_si.enemies:
		e.hp = 0
	var d13_si: Array = (lg13_si.rewards().drops as Array).filter(func(d): return d.get("guardian_orb", false))
	lg13_si.grant(lg13_si.rewards())
	lg13_si.end_battle(0)
	_check("orb_same_floor_and_standin_no_repeat", s_dup.item_count(3029) == 1
		and not bool(pv13_same.grant) and bool(pv13_same.already_cleared)
		and not bool(pv13_si.grant) and bool(pv13_si.already_cleared)
		and not bool(pv13_si2.grant) and bool(pv13_si2.already_cleared)
		and d13_si.is_empty() and s_dup_reload.item_count(3029) == cnt_before_si,
		[pv13_same, pv13_si, pv13_si2, d13_si])
	# 4b. 反向：先打 14 层替身 749 赢了必给 1 颗 3029，再打正身 118 不给第二颗
	var s_si_first := _tianqi_state("xunchang")
	XState.current = s_si_first
	s_si_first.set_variable(20, 14)
	var lg14_si := XBattleLogic.new()
	lg14_si.setup(749, s_si_first)
	for e in lg14_si.enemies:
		e.hp = 0
	lg14_si.grant(lg14_si.rewards())
	lg14_si.end_battle(0)
	var pv14_main := XTianqiDrop.preview_guardian_orb(s_si_first, 118)
	_check("orb_standin_first_blocks_main", s_si_first.item_count(3029) == 1
		and XTianqiDrop.guardian_orb_claimed(s_si_first, 14)
		and not bool(pv14_main.grant) and bool(pv14_main.already_cleared), [s_si_first.item_count(3029), pv14_main])
	# 5. 旧档已过的层读档不补发（新口径只对以后的首胜生效）
	var s_legacy := _tianqi_state("xunchang")
	s_legacy.set_variable(20, 21)  # 1～20 层均已过，且没有 orb_got 记录
	s_legacy.set_variable(861, 1)
	s_legacy.set_variable(868, 1)
	var s_legacy_loaded := XState.from_dict(JSON.parse_string(JSON.stringify(s_legacy.to_dict())))
	XState.current = s_legacy_loaded
	var backfill_sum := 0
	for oid in [3027, 3028, 3029, 3030, 3031]:
		backfill_sum += s_legacy_loaded.item_count(oid)
	var pv_leg1 := XTianqiDrop.preview_guardian_orb(s_legacy_loaded, 4)
	var pv_leg13 := XTianqiDrop.preview_guardian_orb(s_legacy_loaded, 111)
	var pv_leg13_si := XTianqiDrop.preview_guardian_orb(s_legacy_loaded, 748)
	var pv_leg20 := XTianqiDrop.preview_guardian_orb(s_legacy_loaded, 456)
	var lg_leg13 := XBattleLogic.new()
	lg_leg13.setup(111, s_legacy_loaded)
	for e in lg_leg13.enemies:
		e.hp = 0
	var d_leg13: Array = (lg_leg13.rewards().drops as Array).filter(func(d): return d.get("guardian_orb", false))
	lg_leg13.grant(lg_leg13.rewards())
	lg_leg13.end_battle(0)
	# 未过的 21 层（var20=21）首胜仍必给 1 颗 3030
	var lg_leg21 := XBattleLogic.new()
	lg_leg21.setup(457, s_legacy_loaded)
	for e in lg_leg21.enemies:
		e.hp = 0
	var d_leg21: Array = (lg_leg21.rewards().drops as Array).filter(func(d): return d.get("guardian_orb", false))
	lg_leg21.grant(lg_leg21.rewards())
	lg_leg21.end_battle(0)
	_check("orb_legacy_cleared_no_backfill_future_ok", backfill_sum == 0 and s_legacy_loaded.orb_state.inbox.is_empty()
		and not bool(pv_leg1.grant) and bool(pv_leg1.already_cleared)
		and not bool(pv_leg13.grant) and bool(pv_leg13.already_cleared)
		and not bool(pv_leg13_si.grant) and bool(pv_leg13_si.already_cleared)
		and not bool(pv_leg20.grant) and bool(pv_leg20.already_cleared)
		and d_leg13.is_empty() and not XTianqiDrop.guardian_orb_claimed(s_legacy_loaded, 13)
		and d_leg21.size() == 1 and int(d_leg21[0].id) == 3030 and s_legacy_loaded.item_count(3030) == 1
		and XTianqiDrop.guardian_orb_claimed(s_legacy_loaded, 21),
		[backfill_sum, pv_leg13, d_leg13, d_leg21])
	# 6. 西游档零改动 + 回退开关 GUARDIAN_ORB = false + 与 GENERIC = false 解耦
	var old := XState.new_game_blank()
	old.set_variable(20, 1)
	XState.current = old
	var pv_old := XTianqiDrop.preview_guardian_orb(old, 4)
	var pv_old_13 := XTianqiDrop.preview_guardian_orb(old, 111)
	var lg_old := XBattleLogic.new()
	lg_old.setup(111, old)
	for e in lg_old.enemies:
		e.hp = 0
	_check("orb_xiyou_untouched", not XTianqiDrop.guardian_orb_on(old) and not bool(pv_old.grant) and not bool(pv_old_13.grant)
		and (lg_old.rewards().drops as Array).filter(func(d): return d.get("guardian_orb", false)).is_empty(), [pv_old, pv_old_13])
	lg_old.end_battle(1)
	var s_off := _tianqi_state("xunchang")
	XState.current = s_off
	s_off.set_variable(20, 1)
	XTianqiDrop.GUARDIAN_ORB = false
	var pv_off := XTianqiDrop.preview_guardian_orb(s_off, 4)
	var pv_off_13 := XTianqiDrop.preview_guardian_orb(s_off, 111)
	var lg_off := XBattleLogic.new()
	lg_off.setup(4, s_off)
	for e in lg_off.enemies:
		e.hp = 0
	var off_drops: Array = (lg_off.rewards().drops as Array).filter(func(d): return d.get("guardian_orb", false))
	lg_off.grant(lg_off.rewards())
	lg_off.end_battle(0)
	XTianqiDrop.GUARDIAN_ORB = true
	_check("orb_switch_off", not bool(pv_off.grant) and not bool(pv_off_13.grant)
		and off_drops.is_empty() and not XTianqiDrop.guardian_orb_claimed(s_off, 1), [pv_off, pv_off_13, off_drops])
	XTianqiDrop.GENERIC = false
	var lg_only_orb := XBattleLogic.new()
	lg_only_orb.setup(4, s_off)
	for e in lg_only_orb.enemies:
		e.hp = 0
	var only_orb: Array = (lg_only_orb.rewards().drops as Array).filter(func(d): return d.get("guardian_orb", false))
	XTianqiDrop.GENERIC = true
	lg_only_orb.end_battle(1)
	_check("orb_independent_of_generic", only_orb.size() == 1 and int(only_orb[0].id) == 3027, only_orb)


## 第四期：挂机屏蔽掉落时低于门槛的折成钱；图鉴掉率用招牌面板概率、不列交给通用掉落的行
func _filter_and_book() -> void:
	var s := _tianqi_state()
	s.map_id = 13  # 六层：门槛优秀，低一档是普通
	s.set_variable(20, 6)
	var troop := int(XDB.map(13).encounterList[0].troopId)
	var lg := XBattleLogic.new()
	lg.setup(troop, s)
	var low := XTianqiDrop.pick(s, 6, 0, [], 0.9, 0.3)
	var ok := XTianqiDrop.pick(s, 6, 1, [], 0.9, 0.3)
	_check("filter_idle_keeps_all", XTianqiDrop._auto_sell(lg, [low, ok]).size() == 2)
	s.hang_up_active = true
	s.hang_up_origin = Vector2i(1, 1)
	s.flags.erase("HangUpProhibited")
	XHangUp.settings(s)["DropShield"] = true
	var kept: Array = XTianqiDrop._auto_sell(lg, [low, ok])
	var price := XTianqiMoney.sell_price_grade(s, XQuality.grade(XDB.rec("Weapons" if int(low.kind) == 2 else "Armors", int(low.id))))  # 金钱重构：按品质的卖价
	_check("auto_sell_uses_money_price", price > 0, price)
	_check("filter_sells_below_gate", XHangUp.is_active(s) and kept.size() == 1 and kept[0] == ok and int(lg.get_meta("tianqi_generic_gold", -1)) == price, [kept, lg.get_meta("tianqi_generic_gold", -1), price])
	var gold := s.gold
	_check("filter_gold_granted", XTianqiDrop.grant_sold(lg) == price and s.gold == gold + price and XTianqiDrop.grant_sold(lg) == 0)
	s.hang_up_active = false
	lg.end_battle(1)
	# 图鉴：一只带低品质装备的怪，列表里不出现那些行；概率等于招牌面板概率
	var enemy: Dictionary = {}
	for e in XDB.table("Enemies"):
		if not e is Dictionary:
			continue
		var all: Array = (e.get("dropItems", []) as Array).filter(func(d): return int(d.kind) > 0 and float(d.denominator) > 0).map(func(d): return [int(d.kind), int(d.dataId)])
		all.append_array(XBattleLogic._extra_drops(e).map(func(x): return [int(x.kind), int(x.id)]))
		if (e.get("dropItems", []) as Array).any(func(d): return int(d.kind) == 1 and float(d.denominator) > 1) and all.any(func(r): return not XTianqiDrop.keeps_row(s, r[0], r[1])):
			enemy = e
			break
	var rows: Array = XMapTransfer.drops(s, enemy)
	_check("book_rows_cut", not enemy.is_empty() and not rows.is_empty() and rows.all(func(r): return XTianqiDrop.keeps_row(s, int(r.kind), int(r.id))), rows.size())
	var item_row: Dictionary = rows.filter(func(r): return int(r.kind) == 1)[0]
	var raw := 0.0
	for d in enemy.dropItems:
		if int(d.kind) == 1 and int(d.dataId) == int(item_row.id):
			raw = 1.0 / float(d.denominator)
			break
	_check("book_rate_signature", absf(float(item_row.rate) - minf(100.0, XTianqiDrop.signature_base(1, int(item_row.id), raw) * XTianqiDrop.legacy_party_mult(s) * 100.0)) < 0.002, [item_row.rate, raw])
	XTianqiDrop.roll_signature(s, "%d:1:%d" % [int(enemy.id), int(item_row.id)], 0.0001)
	_check("book_fails_shown", int(XMapTransfer.drops(s, enemy).filter(func(r): return int(r.kind) == 1 and int(r.id) == int(item_row.id))[0].fails) >= 0)


func _switches() -> void:
	var s := _tianqi_state("lianyu")
	XTianqiDrop.DIFFICULTY = false
	_check("switch_difficulty", XTianqiDrop.difficulty_mult(s) == 1.0 and XTianqiDrop.drop_diff_mult(s) == 1.0)
	XTianqiDrop.DIFFICULTY = true
	XTianqiDrop.GENERIC = false
	s.map_id = 3
	_check("switch_generic", not XTianqiDrop.generic_on(s) and XTianqiDrop.roll(s, [], func(): return 0.1).is_empty() and XTianqiDrop.keeps_row(s, 2, 1))
	XTianqiDrop.GENERIC = true
	XTianqiDrop.BONUS = false
	_check("switch_bonus", not XTianqiDrop.bonus_on(s) and XTianqiDrop.generic_on(s))
	XTianqiDrop.BONUS = true
	XTianqiDrop.ENABLED = false
	_check("switch_all", not XTianqiDrop.on(s) and not XTianqiDrop.generic_on(s) and not XTianqiDrop.bonus_on(s))
	XTianqiDrop.ENABLED = true
