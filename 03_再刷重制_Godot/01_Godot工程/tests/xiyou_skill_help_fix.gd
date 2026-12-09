extends Node
## T590 说明卡公式显示专项（XSkillHelpFix，只改显示）：
## 一、随机倍率：全技能表里公式带 Math.random 的招，说明卡写出的区间＝从公式反算的 M～M+N−1（不是照着修正表抄）。
## 二、消耗：按角色出卡时＝实扣链 skill_cost（难度被动让消耗变高）；没角色时用固定值；定值消耗行不再和表值打架。
## 三、开关关掉回原版说明；公式、数据库记录不被改。
## 四、天启篇：消耗跟改写后的实扣链；没改写的随机招照样写区间。
## 五、战斗入口（XHelpCard.show_for）：本场的消耗加费（饥荒线枯竭者）算进说明卡，和技能列表、实扣一致。
## 六、T770 西游档原版遗留 18 招（17 招公式补全＋10056 缺 size= 容错）＋7327「伤害公式：」归类，数与 XDamage.eval_formula 一致；天启篇零变化。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
## 原版说明本来就写对的（不进修正表）
const ALREADY_RIGHT := [5601, 5636, 6039, 10035, 10558]
const ZZB := 36
const STAFF := 3589
var results: Array = []


func _ready() -> void:
	TestEnv.isolate("xiyou_skill_help_fix")
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _card(obj: Dictionary, who = null) -> String:
	XHelpCard.cost_actor = who
	var rows := XHelpCard.content(obj, "skill")
	XHelpCard.cost_actor = null
	return XHelpCard.plain("\n".join(rows.map(func(r): return str(r[0]))))


func _lines(card: String, key: String) -> Array:
	var out := []
	for m in RegEx.create_from_string(key + "[：:]\\s*(\\d+)\\s*(?:MP|TP)").search_all(card):
		out.append(int(m.get_string(1)))
	return out


func _run() -> void:
	var s := XState.new()
	XState.current = s
	s.add_actor(ZZB)
	_ranges()
	_legacy_t770(s)
	_costs(s)
	_tianqi()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _ranges() -> void:
	var rx := RegEx.create_from_string("(1\\+)?Math\\.floor\\(Math\\.random\\(\\)\\*(\\d+)\\)(?:\\+(\\d+))?")
	var found := []
	var bad := []
	var table: Array = XDB.table("Skills")
	for id in range(1, table.size()):
		if table[id] == null:
			continue
		var rec := XDB.rec("Skills", id)
		var formula := str(rec.get("damage", {}).get("formula", ""))
		var ms := rx.search_all(formula)
		if ms.is_empty() or int(rec.damage.type) == 0:
			continue
		found.append(id)
		var before := str(rec.note)
		var card := _card(rec)
		for m in ms:
			var n := int(m.get_string(2))
			var lo := int(m.get_string(3)) + (1 if m.get_string(1) != "" else 0)
			var hi := lo + n - 1
			# 修正过的写「a～b」；原版本来就对的写「a~b」「a-b」「a倍-b倍」
			var want := "(?<!\\d)%d(?:～|~|-|倍-)%d(?!\\d)" % [lo, hi]
			if RegEx.create_from_string(want).search(card) == null:
				bad.append([id, rec.name, lo, hi, card])
		if str(rec.note) != before or str(rec.damage.formula) != formula:
			bad.append([id, "记录被改了"])
		if card.contains("?") or card.contains("未知"):
			bad.append([id, "还有问号", card])
	_check("random_all_shown", bad.is_empty(), bad.slice(0, 5))
	var expect: Array = XSkillHelpFix.RANGES.keys() + ALREADY_RIGHT
	expect.sort()
	_check("random_list_complete", found == expect and found.size() == 62, [found.size(), found.filter(func(i): return not expect.has(i)), expect.filter(func(i): return not found.has(i))])
	var stale := []
	for id in XSkillHelpFix.RANGES:
		for p in XSkillHelpFix.RANGES[id]:
			if not str(XDB.rec("Skills", id).note).contains(str(p[0])):
				stale.append([id, p[0]])
	_check("table_matches_notes", stale.is_empty(), stale)
	_check("staff_text", _card(XDB.rec("Skills", STAFF)).contains("(10000+物攻*125) ×50～249 随机"), _card(XDB.rec("Skills", STAFF)))
	XSkillHelpFix.RANGE_FIX = false
	_check("range_switch_off", _card(XDB.rec("Skills", STAFF)).contains("* ?"))
	XSkillHelpFix.RANGE_FIX = true
	var other := _card(XDB.rec("Skills", 6270))
	_check("note_6270_one_rule", other.contains("目标生命值不高于上限的30%时，公式中的120000改为1200000，伤害×0～99 随机。其余情况伤害×0～19 随机") and other.contains("[120000+") and str(XDB.rec("Skills", 6270).damage.formula).contains("(1200000+") and str(XDB.rec("Skills", 6270).damage.formula).contains(": (120000+") and not other.contains("倍率*5"), other)
	for pair in [[3517, "×10～49 随机"], [5588, "×0～19 随机"], [5592, "×0～299 随机"], [9926, "×0～9 随机"]]:
		var c := _card(XDB.rec("Skills", pair[0]))
		_check("wording_%d" % pair[0], c.contains(pair[1]) and not c.contains("随机数") and not c.contains("随机倍率"), c)
	XSkillHelpFix.LEGACY_FORMULA_FIX = false
	_check("hidden_formula_kept_switch_off", _card(XDB.rec("Skills", 10530)).contains("伤害：?"), _card(XDB.rec("Skills", 10530)))
	XSkillHelpFix.LEGACY_FORMULA_FIX = true


func _costs(s: XState) -> void:
	var a: XActor = s.actor(ZZB)
	var logic := XBattleLogic.new()
	var staff := XDB.rec("Skills", STAFF)
	_check("base_cost", _lines(_card(staff, a), "消耗") == [30], _card(staff, a))
	_check("no_actor_cost", _lines(_card(staff), "消耗") == [30])
	for passive in [2896, 2878, 2875]:  # 轮回模式难度被动：ConsumeReduceAll -100%、-15%、-25%（Kyo 截图的 72TP）
		a.learn_skill(passive)
	a.refresh_passive()
	var real := int(logic.skill_cost(a, staff).tp)
	_check("difficulty_raises_cost", real == 72, real)
	_check("card_follows_actor", _lines(_card(staff, a), "消耗") == [real], _card(staff, a))
	_check("record_untouched", int(staff.tpCost) == 30 and int(XDB.rec("Skills", STAFF).tpCost) == 30)
	XSkillHelpFix.COST_FIX = false
	_check("cost_switch_off", _lines(_card(staff, a), "消耗") == [30], _card(staff, a))
	XSkillHelpFix.COST_FIX = true
	# 定值消耗行写错的五个
	var c9944 := _card(XDB.rec("Skills", 9944))
	_check("note_tp_cost_wins", _lines(c9944, "消耗") == [200], c9944)
	for id in [2802, 2806, 3887, 3897]:
		var c := _card(XDB.rec("Skills", id))
		_check("free_shows_zero_%d" % id, _lines(c, "消耗") == [0] and not c.contains("TP消耗：50"), c)
	# 按最大魔法比例的招：按角色算出定值
	var mp := XDB.rec("Skills", 10020)
	var want := int(logic.skill_cost(a, mp).mp)
	_check("percent_mp_actor", _lines(_card(mp, a), "消耗").has(want) and not _lines(_card(mp, a), "消耗").has(5000), [want, _card(mp, a)])
	_check("percent_mp_no_actor_kept", _card(mp).contains("5000MP"), _card(mp))
	# 夹在介绍文字里的定值消耗：清掉，只留实扣的消耗行
	var sword := XDB.rec("Skills", 9998)
	var cs := _card(sword, a)
	var cost9998: Dictionary = logic.skill_cost(a, sword)
	_check("note_9998_no_stale_cost", not cs.contains("消耗15") and cs.contains("老剑神李淳罡的绝学") and _lines(cs, "消耗") == [int(cost9998.mp), int(cost9998.tp)] and int(cost9998.tp) == 24 and int(cost9998.mp) == 1200, [cost9998, cs])
	var gone := XSkillHelpFix.STALE_COST.keys().filter(func(i): return RegEx.create_from_string(str(XSkillHelpFix.STALE_COST[i][0])).search(str(XDB.rec("Skills", i).note)) == null)
	gone.append_array(XSkillHelpFix.STALE_LINES.keys().filter(func(i): return RegEx.create_from_string(str(XSkillHelpFix.STALE_LINES[i])).search(str(XDB.rec("Skills", i).note)) == null))
	_check("stale_cost_table_matches", gone.is_empty(), gone.map(func(i): return [i, XDB.rec("Skills", i).note]))
	var c10462 := _card(XDB.rec("Skills", 10462), a)
	_check("note_10462_no_stale_cost", not c10462.contains("150怒气") and not _card(XDB.rec("Skills", 10458), a).contains("75怒气"), c10462)
	_check_10458(a, logic)
	_check_10462(a, logic)
	# 全表扫一遍：按角色出卡时，凡是写成定值的消耗都等于实扣
	var bad := []
	var table: Array = XDB.table("Skills")
	for id in range(1, table.size()):
		if table[id] == null or XCharacterHelp.target(table[id]):
			continue
		var rec := XDB.rec("Skills", id)
		if int(rec.get("tpCost", 0)) <= 0 and int(rec.get("mpCost", 0)) <= 0:
			continue
		var card := _card(rec, a)
		var cost: Dictionary = logic.skill_cost(a, rec)
		for kind in ["MP", "TP"]:
			for m in RegEx.create_from_string("(?m)(?:^|\\s)(?:消耗[：:]\\s*(\\d+)%s|%s消耗[：:]\\s*(\\d+))(?![\\d%%％])" % [kind, kind]).search_all(card):
				var shown := int(m.get_string(1) if m.get_string(1) != "" else m.get_string(2))
				if shown != int(cost[kind.to_lower()]):
					bad.append([id, rec.name, kind, shown, int(cost[kind.to_lower()])])
	# 运行时记录里自己要收费的招：介绍文字里不许再夹别的定值消耗（「消耗10tp」「消耗：75怒气」这类）
	var loose := []
	for id in range(1, table.size()):
		if table[id] == null or XCharacterHelp.target(table[id]):
			continue
		var rec := XDB.rec("Skills", id)
		if int(rec.get("tpCost", 0)) <= 0 and int(rec.get("mpCost", 0)) <= 0:
			continue
		var card := _card(rec, a)
		var cost: Dictionary = logic.skill_cost(a, rec)
		for m in RegEx.create_from_string("(?i)(?:消耗|耗费|耗)[：:]?\\s*(\\d+)\\s*(?:点)?(tp|mp|怒气|能量|魔法)").search_all(card):
			var v := int(m.get_string(1))
			if v != int(cost.tp if m.get_string(2).to_lower() in ["tp", "怒气", "能量"] else cost.mp):
				loose.append([id, rec.name, m.get_string(0), cost])
	_check("no_loose_cost_text", loose.is_empty(), loose)
	_check("all_static_costs_match", bad.is_empty(), bad.slice(0, 8))


## 10458：卡上写的是状态效果（2720：生命上限×0.01、2 回合），不是扣生命
func _check_10458(a: XActor, logic: XBattleLogic) -> void:
	var rec := XDB.rec("Skills", 10458)
	var state := XDB.rec("States", 2720)
	var mhp_rate := (state.traits as Array).filter(func(t): return int(t.code) == 21 and int(t.dataId) == 0).map(func(t): return float(t.value))
	_check("state_2720_matches_text", str(rec.note).contains("Add State 2720: user") and mhp_rate == [0.01] and int(state.minTurns) == 2 and int(state.maxTurns) == 2, [mhp_rate, state.minTurns, state.maxTurns])
	_check("hp_not_charged_10458", XBattleLogic.skill_hp_cost(a, rec) == 0)
	for who in [a, null]:
		var c := _card(rec, who)
		_check("note_10458_state_%s" % ("actor" if who != null else "plain"), c.contains("施放后生命上限降至原来的1%，持续2回合") and not c.contains("99.99") and not c.contains("另耗") and c.contains("3段伤害"), c)


## 10462：旧「释放需求」行不再出；没角色时写清另加 15%，有角色时只看消耗栏
func _check_10462(a: XActor, logic: XBattleLogic) -> void:
	var rec := XDB.rec("Skills", 10462)
	var cost: Dictionary = logic.skill_cost(a, rec)
	var with := _card(rec, a)
	_check("note_10462_actor", not with.contains("释放需求") and not with.contains("最大魔法的15%") and _lines(with, "消耗") == [int(cost.mp), int(cost.tp)] and with.contains("四段伤害"), [cost, with])
	var without := _card(rec)
	_check("note_10462_plain", not without.contains("释放需求") and without.contains("基础魔法消耗另加最大魔法的15%") and _lines(without, "消耗") == [9999, 150], without)
	XSkillHelpFix.COST_FIX = false
	_check("note_10462_switch_off", _card(rec).contains("释放需求") and _card(XDB.rec("Skills", 10458)).contains("最大生命的99.99%"), _card(rec))
	XSkillHelpFix.COST_FIX = true


func _tianqi() -> void:
	var t: XState = XTianqi.start_new_game(3, "jianxian", [1, 2, 3, 4, 5])
	XTianqi.take_pending()
	XTianqi._joining = true
	t.add_actor(ZZB)
	XTianqi._joining = false
	XState.current = t
	XTianqiSkills.reload_table()
	_check("tq_cards_on", XTianqiSkills.cards_on())
	_check("tq_unreworked_random_fixed", _card(XDB.rec("Skills", 3907)).contains("×50～249 随机"), _card(XDB.rec("Skills", 3907)))
	var a: XActor = t.actor(ZZB)
	var staff := XDB.rec("Skills", STAFF)
	var real := int(XBattleLogic.new().skill_cost(a, staff).tp)
	_check("tq_cost_follows", int(staff.tpCost) == 100 and _lines(_card(staff, a), "消耗") == [real], [real, _card(staff, a)])
	_tianqi_t770_zero_diff()
	_battle_cost(t, a)


## T770：西游档 18 招原版遗留补公式＋7327 归类，关键数字与 XDamage.eval_formula 实际结算一致
func _legacy_t770(_s: XState) -> void:
	var a := XActor.new().setup(ZZB)
	a.change_level(60)
	var b := XEnemy.new().setup(1, 2, 100.0)
	var vars := []
	vars.resize(1600)
	vars.fill(0)
	# 给有变量依赖的公式设置非零测试值，验证实际结算数值与卡面系数精确吻合
	vars[1204] = 6    # 太极层数 = 6
	vars[1510] = 300  # 五河琴里火力值 = 300
	vars[1570] = 1    # 一护剧情变量（1 + 1 + 2 = 4 → 4/18）
	vars[1575] = 1
	XSkillMastery.set_level(a, 4922, 2)
	XSkillMastery.set_level(a, 10056, 3)
	var six_other: float = a.mhp + a.mmp + a.def + a.mdf + a.agi + a.luk
	var expected := {
		9961: {"must": ["伤害：物攻×1000+魔攻×1000"], "val": a.atk * 1000.0 + a.mat * 1000.0},
		9964: {"must": ["伤害：88488+物攻×5+魔攻×5"], "val": 88488.0 + a.atk * 5.0 + a.mat * 5.0},
		9965: {"must": ["伤害：88488+物攻×5+魔攻×5"], "val": 88488.0 + a.atk * 5.0 + a.mat * 5.0},
		9966: {"must": ["伤害：88488+物攻×5+魔攻×5"], "val": 88488.0 + a.atk * 5.0 + a.mat * 5.0},
		9967: {"must": ["伤害：88488+物攻×5+魔攻×5"], "val": 88488.0 + a.atk * 5.0 + a.mat * 5.0},
		7020: {"must": ["伤害：3000+(物攻+魔攻)×33"], "val": 3000.0 + (a.atk + a.mat) * 33.0},
		7022: {"must": ["伤害：3000+(物攻+魔攻)×33"], "val": 3000.0 + (a.atk + a.mat) * 33.0},
		7023: {"must": ["伤害：3000+(物攻+魔攻)×33"], "val": 3000.0 + (a.atk + a.mat) * 33.0},
		5860: {"must": ["伤害：1500+[(物攻+魔攻)×30+生命上限+魔法上限+物防+魔防+敏捷+幸运]×(1+太极层数/3)"], "val": 1500.0 + ((a.atk + a.mat) * 30.0 + six_other) * (1.0 + 6.0 / 3.0)},
		5862: {"must": ["伤害：1500+[(物攻+魔攻)×40+生命上限+魔法上限+物防+魔防+敏捷+幸运]×(1+太极层数/3)"], "val": 1500.0 + ((a.atk + a.mat) * 40.0 + six_other) * (1.0 + 6.0 / 3.0)},
		5848: {"must": ["伤害：5500+(物攻+魔攻)×60×(1+太极层数)+(生命上限+魔法上限+物防+魔防+敏捷+幸运)×(10+太极层数)"], "val": 5500.0 + (a.atk + a.mat) * 60.0 * (1.0 + 6.0) + six_other * (10.0 + 6.0)},
		5852: {"must": ["伤害：3500+(物攻+魔攻)×40×(1+太极层数)+(生命上限+魔法上限+物防+魔防+敏捷+幸运)×(10+太极层数)"], "val": 3500.0 + (a.atk + a.mat) * 40.0 * (1.0 + 6.0) + six_other * (10.0 + 6.0)},
		5853: {"must": ["伤害：1500+(物攻+魔攻)×30×(1+太极层数)+(生命上限+魔法上限+物防+魔防+敏捷+幸运)×(4+太极层数)"], "val": 1500.0 + (a.atk + a.mat) * 30.0 * (1.0 + 6.0) + six_other * (4.0 + 6.0)},
		4922: {"must": ["伤害：(9500+物攻×15−敌·魔攻×16)×30×(1+技能等级)"], "val": (9500.0 + a.atk * 15.0 - b.mat * 16.0) * 30.0 * (1.0 + 2.0)},
		10530: {"must": ["伤害：(10000000+物攻×1000+魔攻)×127×剧情进度(1/18～1)（未满50级×0.3，真正的天锁斩月×1.23）"], "val": (10000000.0 + a.atk * 1000.0 + a.mat) * 127.0 * (4.0 / 18.0)},
		10531: {"must": ["伤害：(10000000+物攻×1000+魔攻)×127×剧情进度(1/18～1)（未满50级×0.3，真正的天锁斩月×1.23）"], "val": (10000000.0 + a.atk * 1000.0 + a.mat) * 127.0 * (4.0 / 18.0)},
		10544: {"must": ["伤害：(10000000+物攻×1000+魔攻)×127×剧情进度(1/18～1)（未满50级×0.3，真正的天锁斩月×1.23）"], "val": (10000000.0 + a.atk * 1000.0 + a.mat) * 127.0 * (4.0 / 18.0)},
		10056: {"must": ["伤害：[5000+己·物理攻击*500]*[1+火力值/100]*[1+技能等级]*[1+自身等级*0.25]"], "val": (5000.0 + a.atk * 500.0) * (1.0 + 300.0 / 100.0) * (1.0 + 3.0) * (1.0 + 60.0 * 0.25)},
	}
	var bad_card := []
	var bad_eval := []
	for id in expected:
		var rec := XDB.rec("Skills", int(id))
		var note_before := str(rec.note)
		var rows := XHelpCard.content(rec, "skill")
		var tags := XHelpCard.section_tags(rows, rec)
		var card := XHelpCard.plain("\n".join(rows.map(func(r): return str(r[0]))))
		var has_formula_tag := tags.has("formula")
		var ok_text := has_formula_tag and not card.contains("伤害：?") and not card.contains("1500+未知") and not card.contains("全属性相关伤害") and str(rec.note) == note_before
		for sub in expected[id].must:
			ok_text = ok_text and card.contains(str(sub))
		if not ok_text:
			bad_card.append([id, has_formula_tag, card])
		var got_val := XDamage.eval_formula(rec, a, b, vars)
		var want_val: float = float(expected[id].val)
		if absf(got_val - want_val) > maxf(1.0, absf(want_val) * 1e-6):
			bad_eval.append([id, got_val, want_val])
	_check("t770_18_cards_shown", bad_card.is_empty(), bad_card.slice(0, 4))
	_check("t770_18_formulas_match_eval", bad_eval.is_empty(), bad_eval.slice(0, 4))
	# 动态生成验证：改副本公式系数后说明卡自动跟随
	var dyn := XDB.rec("Skills", 7020).duplicate(true)
	dyn.damage.formula = "4500+(a.atk+a.mat)*77"
	_check("t770_dynamic_from_formula", _card(dyn).contains("伤害：4500+(物攻+魔攻)×77"), _card(dyn))
	# 五河琴里 10056 随 XXiyouNerf 开关动态变化＋LEGACY_NOTE_FIX 回退
	XXiyouNerf.KOTORI_T624 = false
	XXiyouNerf.clear_cache()
	var c10056_t465 := _card(XDB.rec("Skills", 10056))
	XXiyouNerf.KOTORI_T624 = true
	XXiyouNerf.clear_cache()
	_check("t770_10056_follows_nerf_switch", c10056_t465.contains("[5000+己·物理攻击*300]*[1+火力值*2]"), c10056_t465)
	XHelpCard.LEGACY_NOTE_FIX = false
	var c10056_off := _card(XDB.rec("Skills", 10056))
	XHelpCard.LEGACY_NOTE_FIX = true
	_check("t770_10056_missing_size_switch_off", not c10056_off.contains("火力值"), c10056_off)
	# 7327「伤害公式：」归类为 formula；开关关时回 effect
	var s7327 := XDB.rec("Skills", 7327)
	var r7327 := XHelpCard.content(s7327, "skill")
	var t7327 := XHelpCard.section_tags(r7327, s7327)
	var d7327 := XHelpCard.skin_card_data(r7327, s7327)
	var sec_tags7327 := (d7327.sections as Array).map(func(sec): return str(sec.tag))
	XHelpCard.LEGACY_NOTE_FIX = false
	var t7327_off := XHelpCard.section_tags(XHelpCard.content(s7327, "skill"), s7327)
	XHelpCard.LEGACY_NOTE_FIX = true
	_check("t770_7327_formula_section", t7327.has("formula") and sec_tags7327.has("formula") and not t7327_off.has("formula"), [t7327, sec_tags7327, t7327_off])
	# 缺空格的 size=18（如 5762/10111）不被 _pos_no_size_re 误吃进正文
	for sid in [5762, 10111]:
		var c := _card(XDB.rec("Skills", sid))
		_check("t770_no_size_leak_%d" % sid, not c.contains("size="), c)


## T770：天启篇零变化（18 招＋7327＋缺 size= 装备，开关前后 XHelpCard.content 与 section_tags 逐行一致）
func _tianqi_t770_zero_diff() -> void:
	var check_skills := [9961, 9964, 9965, 9966, 9967, 7020, 7022, 7023, 5860, 5862, 5848, 5852, 5853, 10530, 10531, 10544, 4922, 10056, 7327, 5762, 10111]
	var diffs := []
	for sid in check_skills:
		var rec := XDB.rec("Skills", sid)
		var r_on := XHelpCard.content(rec, "skill")
		var t_on := XHelpCard.section_tags(r_on, rec)
		XSkillHelpFix.LEGACY_FORMULA_FIX = false
		XHelpCard.LEGACY_NOTE_FIX = false
		var r_off := XHelpCard.content(rec, "skill")
		var t_off := XHelpCard.section_tags(r_off, rec)
		XSkillHelpFix.LEGACY_FORMULA_FIX = true
		XHelpCard.LEGACY_NOTE_FIX = true
		if JSON.stringify(r_on) != JSON.stringify(r_off) or t_on != t_off:
			diffs.append(["skill", sid])
	for pair in [["Weapons", "weapon", [1854, 1855, 1861, 1869, 4002, 4003]], ["Armors", "armor", [4296, 4297, 4324, 4405, 4406]]]:
		for gid in pair[2]:
			var rec := XDB.rec(str(pair[0]), int(gid))
			var r_on := XHelpCard.content(rec, str(pair[1]))
			XHelpCard.LEGACY_NOTE_FIX = false
			var r_off := XHelpCard.content(rec, str(pair[1]))
			XHelpCard.LEGACY_NOTE_FIX = true
			if JSON.stringify(r_on) != JSON.stringify(r_off):
				diffs.append([pair[0], gid])
	_check("t770_tianqi_zero_diff", diffs.is_empty(), diffs)
	_check("t770_tianqi_10530_kept", _card(XDB.rec("Skills", 10530)).contains("伤害：?"), _card(XDB.rec("Skills", 10530)))


## 枯竭者在场：真火连击经战斗里的说明卡入口出卡，写的数＝本场 skill_cost＝实扣
func _battle_cost(t: XState, a: XActor) -> void:
	var rec := XDB.rec("Skills", 1083)
	var outside := int(XBattleLogic.new().skill_cost(a, rec).tp)
	var scene := XBattleScene.new()
	t.flags.tianqi["line"] = "famine"
	var armed := XTianqiFamineAlien.prepare("omen", t)
	scene.logic.setup(11, t)
	var real := int(scene.logic.skill_cost(a, rec).tp)
	_check("battle_exhaust_raises", armed and XTianqiFamineAlien.hungry(scene.logic) and scene.logic.actors.has(a) and real > outside, [armed, outside, real])
	var card := XHelpCard.new()
	scene.add_child(card)
	XHelpCard.scene_actor = a
	card.show_for(rec)
	var text := XHelpCard.plain("\n".join(card.rows.map(func(r): return str(r[0]))))
	_check("battle_card_follows_fight", _lines(text, "消耗") == [real], [real, outside, text])
	_check("battle_card_statics_cleared", XHelpCard.cost_actor == null and XHelpCard.cost_logic == null)
	a.tp = a.max_tp()
	var before := a.tp
	scene.logic.pay_skill_cost(a, rec)
	_check("battle_paid_equals_card", int(before - a.tp) == real, [before, a.tp, real])
	XHelpCard.scene_actor = null
	scene.free()
