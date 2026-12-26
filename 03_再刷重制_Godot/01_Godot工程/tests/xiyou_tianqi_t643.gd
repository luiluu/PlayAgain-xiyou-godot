extends Node
## T643（T628 v1.1 第七节 K-C ＋ D305 批复）：13 名输出型超强者落表、全体招主副分算、宿傩终式防重复与权重回归、
## 三笠／饿狼成长态与饿狼星空每回合 2 动回归、TUNE_T643 回退与西游档零改动。

const T541 = preload("res://tests/xiyou_t541_equip_skills.gd")
const SUB_SKILLS := [5696, 5703, 5704, 5705, 5710, 6028, 10126, 10143, 10150, 10151, 10261, 10623]
var results: Array = []
var _h


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _setup(id: int, troop_id := 2, level := 81) -> Array:
	var s := XTianqi.start_new_game(3, "lianyu", [id])
	XTianqi.take_pending()
	if not s.party.has(id):
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	var slots := [id]
	while slots.size() < XState.MAX_BATTLE_MEMBERS:
		slots.append(0)
	s.battle_slots = slots
	s.set_variable(20, 25)
	s.map_id = 4
	XState.current = s
	var a: XActor = s.actor(id)
	a.change_level(level)
	a.refresh_passive()
	a.recover_all()
	var lg: XBattleLogic = _h._make_dummy_battle(s, troop_id, "0000000000000643")
	return [s, lg, a]


func _unit(a, b, id: int) -> float:
	return XTianqiSkills._formula(a, b, XDB.rec("Skills", id), {"kind": "测", "damage": {"stats": {"atk": 1}, "coef": 1}})


func _ratio(a, b, id: int) -> float:
	return XTianqiSkills.formula(a, b, XDB.rec("Skills", id)) / maxf(1e-9, _unit(a, b, id))


func _run() -> void:
	XTianqi.JOIN_GIFTS = false
	XMessageBox.auto = true
	seed(20261202)
	XTianqiSkills.reload_table()
	_h = T541.new()

	_check("default_on", XTianqiBase.TUNE_T643 and XTianqiBase.TUNE_T644 and XTianqiSkills.MAIN_SUB)
	_test_d305_and_pools()
	_test_sub_coef_and_cards()
	_test_sukuna_terminal_regression()
	_test_mikasa_growth()
	_test_garou_growth_and_two_actions()
	_test_rollback_and_xiyou()

	XTianqiBase.TUNE_T643 = true
	XTianqiSkills.reload_table()
	XState.current = null
	_h.free()

	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 一、D305 两个覆写系数、徐凤年普攻不变、三笠／渡鸦／流萤伤池 ≤1.30
func _test_d305_and_pools() -> void:
	var st := _setup(152)
	var lg: XBattleLogic = st[1]
	var xu: XActor = st[2]
	var e: XBattler = lg.enemies[0]
	var r9995 := _ratio(xu, e, 9995)
	var atk1 := XDB.rec("Skills", 1)
	var want_xu_atk1 := (2.0 * xu.atk + 0.01 * xu.mhp) / xu.atk
	var got_xu_atk1 := XTianqiSkills.attack1_formula(xu, e, atk1) / maxf(1e-9, _unit(xu, e, 1))
	_check("d305_xu_9995_and_atk1", is_equal_approx(r9995, 0.40) and absf(got_xu_atk1 - want_xu_atk1) < 1e-6, [r9995, got_xu_atk1, want_xu_atk1])
	lg.end_battle(0)

	st = _setup(171)
	lg = st[1]
	var toji: XActor = st[2]
	e = lg.enemies[0]
	var r10218 := _ratio(toji, e, 10218)
	_check("d305_toji_10218", is_equal_approx(r10218, 0.95) and XToji.shihun_hits() == 2 and float(XTianqiSkills.spec(10218).damage.stats.get("mhp", 0.0)) == 0.0, [r10218, XTianqiSkills.spec(10218).damage])
	lg.end_battle(0)

	# 伤池校验：渡鸦 ≤1.30（1.10×1.05=1.155）、三笠 ≤1.30（1.25×1.04=1.300）、流萤 ≤1.30（1.15）
	var acts: Dictionary = XTianqiSkills.data().get("actors", {})
	var raven_p := 1.0
	for c in acts.get("167", {}).get("conds", []):
		if c is Dictionary and c.has("mult"):
			raven_p *= float(c.mult)
	var mikasa_vb := 1.0 + float(acts.get("95", {}).get("var_bonus", {}).get("cap", 0.0))
	var mikasa_cond := 1.0
	for c in acts.get("95", {}).get("conds", []):
		if c is Dictionary and c.has("mult"):
			mikasa_cond *= float(c.mult)
	var mikasa_p := mikasa_vb * mikasa_cond
	var liuying_p := 1.0
	for c in acts.get("179", {}).get("conds", []):
		if c is Dictionary and c.has("mult"):
			liuying_p *= float(c.mult)
	_check("damage_pools_le_130", raven_p <= 1.30 + 1e-6 and mikasa_p <= 1.30 + 1e-6 and liuying_p <= 1.30 + 1e-6,
		{"raven": raven_p, "mikasa": mikasa_p, "liuying": liuying_p})


## 二、12 个全体招 sub_coef 卡面写法＋真打主副分离
func _test_sub_coef_and_cards() -> void:
	var st := _setup(168, 2)
	var lg: XBattleLogic = st[1]
	var mira: XActor = st[2]
	var es: Array = lg.alive(lg.enemies)
	var bad_cards := []
	for sid in SUB_SKILLS:
		var sp := XTianqiSkills.spec(sid)
		var dm: Dictionary = sp.get("damage", {})
		var c := float(dm.get("coef", 0.0))
		var sc := float(dm.get("sub_coef", 0.0))
		var note := str(XDB.rec("Skills", sid).get("note", ""))
		var want_pick := "选定主目标" if sid == 10126 else "施放时选一名敌人作主目标"
		if not (sc > 0.0 and sc < c and note.contains("主目标") and note.contains("其余每个敌人") and note.contains(want_pick)):
			bad_cards.append([sid, c, sc])
	_check("sub_coef_12_cards", bad_cards.is_empty(), bad_cards)

	# 实打米拉 10150（全体 3 段，coef 1 / sub_coef 0.5）：指定 es[1] 为主目标，主目标伤害高于副目标
	for en in es:
		en.add_param(0, 1.0e8)
		en.param_mark_dirty()
		en.param_refresh()
		en.recover_all()
	var sk := XDB.rec("Skills", 10150).duplicate(true)
	sk.damage.critical = false
	sk.damage.variance = 0
	sk.hitType = 0
	sk.successRate = 100
	var hp_before := [es[0].hp, es[1].hp, es[2].hp]
	lg.act(mira, sk, es[1])
	var dmg := [hp_before[0] - es[0].hp, hp_before[1] - es[1].hp, hp_before[2] - es[2].hp]
	_check("sub_coef_live_hit_split", dmg[1] > dmg[0] * 1.8 and is_equal_approx(dmg[0], dmg[2]) and dmg[0] > 0.0, dmg)
	lg.end_battle(0)


## 三、宿傩终式回归（防 666 万）：split_effects 不重复打终式，且终式倍率除 hit_weight(sd)
func _test_sukuna_terminal_regression() -> void:
	var st := _setup(172, 2, 81)
	var s: XState = st[0]
	var lg: XBattleLogic = st[1]
	var suk: XActor = st[2]
	s.actor_advance[172] = 3
	XSukuna.sync(suk)
	var foe: XBattler = lg.enemies[0]
	foe.add_param(0, 1.0e10)
	foe.param_mark_dirty()
	foe.param_refresh()
	foe.recover_all()
	XSukuna._layers(lg, foe, 3)

	var sk10230 := XDB.rec("Skills", 10230)
	var sd: Dictionary = XTianqiSkills.spec(10230).get("damage", {})
	var eff_coef := float(sd.get("coef", 1.0)) * XTianqiSkills.hit_weight(sd)
	XSukuna.begin(lg, suk, sk10230, [foe])
	var mults := []
	for i in 3:
		XSukuna.term_seg = i
		var seg_m := 1.0
		for op in XSukuna.tq_ops(sk10230, suk, foe):
			if str(op.field) == "finalMultiplier":
				seg_m = float(op.value)
		mults.append(snappedf(seg_m, 0.0001))
	XSukuna.term_seg = 0
	# 模拟 split_effects: 2 连续两次调 XSukuna.apply，只应触发一次终式（3 段）
	var l1: Array = XSukuna.apply(lg, suk, sk10230, foe)
	var l2: Array = XSukuna.apply(lg, suk, sk10230, foe)
	XSukuna.finish(lg, suk, sk10230)
	var h1 := l1.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit").size()
	var h2 := l2.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit").size()
	var want_m := [snappedf(1.0 / eff_coef, 0.0001), snappedf(2.0 / eff_coef, 0.0001), snappedf(3.0 / eff_coef, 0.0001)]
	_check("sukuna_terminal_no_repeat_and_weight", is_equal_approx(eff_coef, 3.0) and h1 == 3 and h2 == 0 and mults == want_m,
		{"eff_coef": eff_coef, "h1": h1, "h2": h2, "mults": mults, "want": want_m})
	lg.end_battle(0)


## 四、三笠成长态回归（验收 4）：锻炼 0 次（弱）→ 锻炼 10 次未四阶（强）→ 锻炼 10 次四阶（超），过实战伤害管线验三档梯级
func _test_mikasa_growth() -> void:
	var st := _setup(95, 2, 81)
	var s: XState = st[0]
	var lg: XBattleLogic = st[1]
	var mk: XActor = st[2]
	var foe: XBattler = lg.enemies[0]
	foe.add_param(0, 1.0e10)
	foe.param_mark_dirty()
	foe.param_refresh()
	foe.recover_all()
	var sk := XDB.rec("Skills", 10731).duplicate(true)
	sk.damage.critical = false
	sk.damage.variance = 0
	sk.hitType = 0
	sk.successRate = 100

	var stages := [
		{"var": 0, "rank": 0, "want_tier": XTier.WEAK},
		{"var": 10, "rank": 3, "want_tier": XTier.STRONG},
		{"var": 10, "rank": 4, "want_tier": XTier.SUPER},
	]
	var tiers := []
	var tier_mults := []
	var live_dmgs := []
	for cfg in stages:
		s.set_variable(1490, int(cfg["var"]))
		s.actor_advance[95] = int(cfg["rank"])
		mk.recover_all()
		mk.tp = 100.0
		var bt := XTianqiSkills.battle_tier(mk, s)
		tiers.append(bt)
		tier_mults.append(XTianqiBalance.tier_damage_mult(bt))
		var hp0 := foe.hp
		lg.act(mk, sk, foe)
		live_dmgs.append(hp0 - foe.hp)

	# 10731 单段 atk×2 × var_bonus(≤1.25) = 2.5，不超名单档上限 4.4；实战伤害随 弱(1.0×)→强(1.5×＋25%)→超(2.5×＋25%) 严格递增
	var cap_sup := XTianqiBase.single_hit_cap(mk, 10731)
	_check("mikasa_growth_tiers", tiers == [XTier.WEAK, XTier.STRONG, XTier.SUPER]
		and tier_mults[0] < tier_mults[1] and tier_mults[1] < tier_mults[2]
		and live_dmgs[0] > 0.0 and live_dmgs[1] > live_dmgs[0] * 1.6 and live_dmgs[2] > live_dmgs[1] * 1.5
		and is_equal_approx(cap_sup, 4.4),
		{"tiers": tiers, "tier_mults": tier_mults, "live_dmgs": live_dmgs, "cap": cap_sup})
	print("T643_MIKASA_GROWTH=", JSON.stringify({"tiers": tiers, "tier_mults": tier_mults, "live_dmgs": live_dmgs, "cap": cap_sup}))
	lg.end_battle(0)


## 五、饿狼成长态＋星空每回合 2 动重点测（验收 4）
func _test_garou_growth_and_two_actions() -> void:
	var st := _setup(173, 2, 81)
	var s: XState = st[0]
	var lg: XBattleLogic = st[1]
	var g: XActor = st[2]
	var foe: XBattler = lg.enemies[0]
	foe.add_param(0, 1.0e10)
	foe.param_mark_dirty()
	foe.param_refresh()
	foe.recover_all()

	var stage_tiers := []
	var stage_plus := []
	var stage_raw_actions := []
	for rank in 7:
		s.actor_advance[173] = rank
		XGarou.sync(g)
		g.refresh_passive()
		stage_tiers.append(XTianqiSkills.battle_tier(g, s))
		stage_plus.append(g.action_plus_set().any(func(p): return is_equal_approx(float(p), 0.05)))
		stage_raw_actions.append(XGarou.action_times(g))
	var want_tiers := [XTier.WEAK, XTier.WEAK, XTier.STRONG, XTier.STRONG, XTier.SUPER, XTier.SUPER, XTier.SUPER]
	var want_plus := [false, false, false, false, false, true, true]
	var want_raw := [1, 1, 1, 1, 1, 2, 2]
	# 天启篇四臂／星空改 5% 再动（T826 D463），西游档照 XGarou.action_times 固定 2 动
	_check("garou_growth_tiers_and_actions", stage_tiers == want_tiers and stage_plus == want_plus and stage_raw_actions == want_raw,
		{"tiers": stage_tiers, "plus05": stage_plus, "raw_actions": stage_raw_actions})

	# 过渡招 10256（翼化）/ 10257（四臂）拆 2 段且单段不超上限
	var n56 := (XTianqiSkills.spec(10256).get("seq", []) as Array).filter(func(o): return str(o.get("op", "")) == "split_effects").map(func(o): return int(o.n))
	var n57 := (XTianqiSkills.spec(10257).get("seq", []) as Array).filter(func(o): return str(o.get("op", "")) == "split_effects").map(func(o): return int(o.n))
	var r56 := _ratio(g, foe, 10256)
	var r57 := _ratio(g, foe, 10257)
	var cap_sup := XTianqiBase.single_hit_cap(g, 10257)
	_check("garou_transition_split2", n56 == [2] and n57 == [2] and r56 <= cap_sup + 1e-6 and r57 <= cap_sup + 1e-6,
		{"n56": n56, "n57": n57, "r56": r56, "r57": r57, "cap": cap_sup})

	# 星空形态每回合 2 动重点测：
	# 1) 验证天启篇 10% 再动可掷出 2 动且 ACTION_CAP 封顶 2 动（即使叠加再动也不超 2）
	s.actor_advance[173] = 6
	XGarou.sync(g)
	g.refresh_passive()
	g.recover_all()
	g.tp = 100.0
	var max_rolled := 0
	for _i in 200:
		max_rolled = maxi(max_rolled, lg.make_action_times(g))
	var capped_extra := XTianqiSkills.cap_actions(g, 4)
	# 2) 真走回合：1 回合内触发 2 动——第 1 动 10261 核裂拳（3段）＋第 2 动 10260 核分裂重力拳（5段）
	lg.start_turn()
	var sk61 := XDB.rec("Skills", 10261).duplicate(true)
	var sk60 := XDB.rec("Skills", 10260).duplicate(true)
	for sk in [sk61, sk60]:
		sk.damage.critical = false
		sk.damage.variance = 0
		sk.hitType = 0
		sk.successRate = 100
	var hp0 := foe.hp
	var logs_a1: Array = lg.act(g, sk61, foe)
	var hp1 := foe.hp
	var logs_a2: Array = lg.act(g, sk60, foe)
	var hp2 := foe.hp
	var dmg_a1 := hp0 - hp1
	var dmg_a2 := hp1 - hp2
	var hits_a1 := logs_a1.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("target"), foe)).size()
	var hits_a2 := logs_a2.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("target"), foe)).size()
	lg.end_turn()

	# 3) 下回合 1 回合内触发 2 动：第 1 动 10262 模式：琦玉（开 saitama）→ 第 2 动 10263 认真一拳（4 段爆发并关 saitama）
	lg.start_turn()
	g.recover_all()
	g.tp = 100.0
	var sk62 := XDB.rec("Skills", 10262)
	var sk63 := XDB.rec("Skills", 10263).duplicate(true)
	sk63.damage.critical = false
	sk63.damage.variance = 0
	sk63.hitType = 0
	sk63.successRate = 100
	var hp3 := foe.hp
	lg.act(g, sk62, g)
	var saitama_on := XGarou.saitama
	var can_63 := lg.can_use(g, sk63)
	var logs_63: Array = lg.act(g, sk63, foe)
	var hp4 := foe.hp
	var dmg_63 := hp3 - hp4
	var hits_63 := logs_63.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("target"), foe)).size()
	var saitama_after := XGarou.saitama
	lg.end_turn()

	_check("garou_star_two_actions_live", max_rolled == 2 and capped_extra == (4 if XTianqiLedger.uncap_actions_on() else 2) and hits_a1 == 3 and hits_a2 == 5 and dmg_a1 > 0.0 and dmg_a2 > 0.0
		and saitama_on and can_63 and hits_63 == 4 and dmg_63 > 0.0 and not saitama_after,
		{"max_rolled": max_rolled, "capped": capped_extra, "hits": [hits_a1, hits_a2, hits_63], "dmg": [dmg_a1, dmg_a2, dmg_63], "saitama": [saitama_on, saitama_after]})
	print("T643_GAROU_2ACT=", JSON.stringify({"max_rolled": max_rolled, "a1_10261": dmg_a1, "a2_10260": dmg_a2, "sum_combo": dmg_a1 + dmg_a2, "serious_10263": dmg_63, "ratio_combo_to_serious": (dmg_a1 + dmg_a2) / maxf(1.0, dmg_63)}))
	lg.end_battle(0)


## 六、TUNE_T643 回退至 T644 与西游档零改动
func _test_rollback_and_xiyou() -> void:
	const T643_CLEARED_PENDING := [5696, 5703, 5704, 5705, 6027, 10126, 10140, 10142, 10148, 10150, 10173, 10230, 10232, 10233, 10256, 10257, 10639]
	var st_on := _setup(152)
	var lg_on: XBattleLogic = st_on[1]
	var xu_on: XActor = st_on[2]
	var on_caps_bad := T643_CLEARED_PENDING.filter(func(sid): return not is_equal_approx(XTianqiBase.single_hit_cap(xu_on, sid), 4.4))
	lg_on.end_battle(0)

	XTianqiBase.TUNE_T871 = false  # T871 也给渡鸦 10126 写了副系数，同理
	XTianqiBase.TUNE_T643 = false
	XTianqiBase.STAT_FOLD = false  # T870 叠在上面，给流萤 10623 另写了主副系数，一起关掉才是 T644 的样子
	XTianqiSkills.reload_table()
	var st := _setup(152)
	var lg: XBattleLogic = st[1]
	var xu: XActor = st[2]
	var e: XBattler = lg.enemies[0]
	var r9995_off := _ratio(xu, e, 9995)
	var d10218_off: Dictionary = XTianqiSkills.spec(10218).damage.stats
	var any_sub_off := SUB_SKILLS.any(func(sid): return XTianqiSkills.spec(sid).get("damage", {}).has("sub_coef"))
	var off_caps_bad := T643_CLEARED_PENDING.filter(func(sid): return not is_equal_approx(XTianqiBase.single_hit_cap(xu, sid), 11.0))
	_check("rollback_to_t644", is_equal_approx(r9995_off, 0.75) and is_equal_approx(float(d10218_off.get("atk", 0.0)), 3.0)
		and is_equal_approx(float(d10218_off.get("mhp", 0.0)), 0.01) and not any_sub_off
		and on_caps_bad.is_empty() and off_caps_bad.is_empty(),
		[r9995_off, d10218_off, any_sub_off, on_caps_bad, off_caps_bad])
	lg.end_battle(0)

	XTianqiBase.TUNE_T871 = true
	XTianqiBase.TUNE_T643 = true
	XTianqiBase.STAT_FOLD = true
	XTianqiSkills.reload_table()
	var sx: XState = _h._make_xiyou([152, 168, 171, 173], 25)
	XState.current = sx
	_check("xiyou_zero_change", not XTianqiSkills.cards_on() and not XTianqiSkills.splits(XDB.rec("Skills", 10150))
		and str(XDB.rec("Skills", 9995).get("meta", {}).get("Cooldown", "")).strip_edges() != "6",
		[XTianqiSkills.cards_on(), XTianqiSkills.splits(XDB.rec("Skills", 10150))])
