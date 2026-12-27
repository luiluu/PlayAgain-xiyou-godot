extends Node
## T642 天启篇全体招主副分算专项（T628 v1.1 第一节 1.2、第六节第 8 件 (a)）：
## 一、伤害：技能行 damage.sub_coef，定了主目标后主目标按 coef、其余按 sub_coef；没定（AI 预演、伤害预览）按 coef；sub_ratio 估副÷主。
## 二、定主目标：玩家／AI 指定的照用；只剩一个目标就是它；敌人照单体点名（嘲讽权重）；我方没指定按首领优先、主伤预演最高。
## 三、整次行动：execute 记主目标、实打主目标吃得多；act 收尾清掉；追加释放沿用同一次行动的主目标。
## 四、智能 AI：主目标挑「主伤比副伤多出来的收益」最大的（副伤已经打死的残血不当主目标）；总分比不分主副时低。
## 五、选目标画面：写了副系数的全体招进选敌（闪红、全体高亮），点的那位作为行动目标返回；没写的照旧。
## 六、边界：没写 sub_coef、西游档、开关 MAIN_SUB 关都不分主副。

const XIAOYAO := 1
const LVSIJI := 2
const SKILL := 315  # 凛冬风暴：魔攻、敌方全体（表里没有 sub_coef，专项临时注入）
var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	XTianqi.JOIN_GIFTS = false
	XMessageBox.auto = true
	seed(20261201)
	XTianqiSkills.reload_table()
	XGojo.unlock_override = 0
	_check("defaults", XTianqiSkills.MAIN_SUB and XTianqiBase.PHASE4)
	# T643：现表已按 K-C 写入全体招 sub_coef；检现表所有 sub_coef 合法，且关 TUNE_T643 后 T643 12 招无 sub_coef
	var bad_sub := []
	for sid in XTianqiSkills.data().skills:
		var sp = XTianqiSkills.data().skills[sid]
		var dm = sp.get("damage", {}) if sp is Dictionary else {}
		if dm is Dictionary and dm.has("sub_coef"):
			var sc := float(dm.sub_coef)
			var c := float(dm.get("coef", 0.0))
			if not (sc > 0.0 and sc < c and int(sp.get("scope", XDB.rec("Skills", int(sid)).get("scope", 0))) == 2):  # 改写行自己给的 scope 优先（小明 8048、8056）
				bad_sub.append([sid, c, sc])
	var t643_was := XTianqiBase.TUNE_T643
	var fold_was := XTianqiBase.STAT_FOLD
	XTianqiBase.TUNE_T643 = false
	XTianqiBase.STAT_FOLD = false  # T870 的表叠在 T643 上面，也给流萤 10623 写了主副倍数；只看 T643 关掉时要一起关
	var t871_was := XTianqiBase.TUNE_T871
	XTianqiBase.TUNE_T871 = false  # T871 也给渡鸦 10126 写了副倍数，同理
	XTianqiSkills.reload_table()
	var t643_off_sub := [5696, 5703, 5704, 5705, 5710, 6028, 10126, 10143, 10150, 10151, 10261, 10623].filter(func(i): return XTianqiSkills.spec(i).get("damage", {}).has("sub_coef"))
	XTianqiBase.TUNE_T643 = t643_was
	XTianqiBase.STAT_FOLD = fold_was
	XTianqiBase.TUNE_T871 = t871_was
	XTianqiSkills.reload_table()
	_check("live_table_sub_valid", bad_sub.is_empty() and t643_off_sub.is_empty(), [bad_sub, t643_off_sub])
	var zhongli_pairs := [5670, 5673].map(func(sid):
		var damage: Dictionary = XTianqiSkills.spec(sid).get("damage", {})
		return [float(damage.get("coef", 0)), float(damage.get("sub_coef", 0))])
	_check("live_table_zhongli_main_sub", zhongli_pairs == [[2.0, 1.0], [2.0, 1.0]], zhongli_pairs)
	_formula()
	_pick()
	_action()
	_smart_ai()
	_edges()
	await _ui()
	XTianqiSkills.reload_table()
	XState.current = XState.new()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _weak_ids() -> Array:
	return XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))


func _state(tianqi := true) -> XState:
	var w := _weak_ids().filter(func(id): return id != LVSIJI)
	var lineup := [XIAOYAO, LVSIJI, w[0], w[1], w[2]]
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
	return s


## 给 315 临时写副系数（主系数的一半）；返回 [主, 副]
func _inject() -> Array:
	XTianqiSkills.reload_table()
	var d: Dictionary = XTianqiSkills.spec(SKILL).damage
	var coef := float(d.coef)
	d["sub_coef"] = coef / 2.0
	return [coef, coef / 2.0]


## 不暴击、不浮动、必中的副本（伤害比较不受随机影响；公式照技能号读改写规格）
func _steady(sk: Dictionary) -> Dictionary:
	var r := sk.duplicate(true)
	r.damage.critical = false
	r.damage.variance = 0
	r.hitType = 0
	r.successRate = 100
	return r


func _formula() -> void:
	var cs := _inject()
	var s := _state()
	var lg := XBattleLogic.new()
	lg.setup(2, s)  # 嘤嘤怪×3（三个一样的敌人）
	var a: XActor = s.actor(XIAOYAO)
	a.change_level(99)
	var sk := XDB.rec("Skills", SKILL)
	var es: Array = lg.alive(lg.enemies)
	_check("fixture", int(sk.scope) == 2 and es.size() == 3 and XTianqiSkills.splits(sk), [sk.scope, es.size()])
	var base := XTianqiSkills.formula(a, es[0], sk)
	_check("no_main_all_full", base > 0.0 and is_equal_approx(XTianqiSkills.formula(a, es[1], sk), base) and is_equal_approx(XTianqiSkills.formula(a, es[2], sk), base), base)
	_check("sub_ratio", is_equal_approx(XTianqiSkills.sub_ratio(a, es[0], sk), cs[1] / cs[0]), XTianqiSkills.sub_ratio(a, es[0], sk))
	XTianqiSkills.set_main(lg, a, sk, es[1], es)
	_check("main_recorded", XTianqiSkills.main_target(a, SKILL) == es[1])
	# T643（修 T642 P2-1）：_mains 已记录主目标时，对副目标调 sub_ratio 仍须屏蔽 _mains 返回正确副/主比
	_check("sub_ratio_ignores_mains", is_equal_approx(XTianqiSkills.sub_ratio(a, es[0], sk), cs[1] / cs[0]), XTianqiSkills.sub_ratio(a, es[0], sk))
	_check("main_full", is_equal_approx(XTianqiSkills.formula(a, es[1], sk), base), XTianqiSkills.formula(a, es[1], sk))
	_check("sub_half", is_equal_approx(XTianqiSkills.formula(a, es[0], sk), base * cs[1] / cs[0]) and is_equal_approx(XTianqiSkills.formula(a, es[2], sk), base * cs[1] / cs[0]),
		[XTianqiSkills.formula(a, es[0], sk), base])
	var via: Dictionary = XFormulaExecution.run_item(sk, a, es[0], {})
	_check("sub_pipeline", via.available and is_equal_approx(float(via.value), base * cs[1] / cs[0]), via)
	# 别人的主目标、别的招不串
	_check("other_user_full", is_equal_approx(XTianqiSkills.formula(s.actor(LVSIJI), es[0], sk), XTianqiSkills.formula(s.actor(LVSIJI), es[1], sk)))
	XTianqiSkills.clear_main(a)
	_check("clear_main", XTianqiSkills.main_target(a, SKILL) == null and is_equal_approx(XTianqiSkills.formula(a, es[0], sk), base))
	lg.end_battle(0)


func _pick() -> void:
	_inject()
	var s := _state()
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var a: XActor = s.actor(XIAOYAO)
	var sk := XDB.rec("Skills", SKILL)
	var es: Array = lg.alive(lg.enemies)
	_check("pick_chosen", XTianqiSkills.main_of(lg, a, sk, es[2], es) == es[2])
	_check("pick_chosen_not_target", XTianqiSkills.main_of(lg, a, sk, s.actor(LVSIJI), es) == es[0])  # 指定的不在目标里：我方按默认（一样的敌人取靠前）
	_check("pick_single", XTianqiSkills.main_of(lg, a, sk, null, [es[1]]) == es[1])
	_check("pick_empty", XTianqiSkills.main_of(lg, a, sk, null, []) == null)
	# T643（T642 P3）：用不同防御怪真测主伤预演最高（es[0]/es[1] 拉高魔防、es[2] 保持低魔防），且已有 _mains[es[0]] 不干扰 main_default
	a.change_level(99)
	es[0].add_param(5, 5000.0)
	es[0].param_refresh()
	es[1].add_param(5, 5000.0)
	es[1].param_refresh()
	var v := es.map(func(t): return float(XDamage.calculate(sk, a, t, {"preview": true, "vars": lg.vars()}).get("value", 0.0)))
	_check("pick_default_diff_dmg", v[2] > v[0] * 1.1 and v[2] > v[1] * 1.1, v)
	XTianqiSkills._mains[a] = {SKILL: es[0]}  # 残留旧主目标 es[0]，main_default 必须屏蔽 _mains 仍选伤害最高的 es[2]
	_check("pick_default_best", XTianqiSkills.main_of(lg, a, sk, null, es) == es[2], v)
	XTianqiSkills.clear_main(a)
	# 首领优先（T945 启封统一首领判定：合成怪看标记或【首领】名字前缀，不再读借壳的 <boss> 备注）：
	# 把高防低伤的 es[1] 设为【首领】，即使 es[2] 伤害更高也必须选首领 es[1]
	var boss_rec: Dictionary = es[1].data().duplicate(true)
	boss_rec.name = "【首领】" + str(boss_rec.get("name", ""))
	es[1].horseman = {"rec": boss_rec, "knight": false}
	_check("pick_default_boss_first", XTianqiCombat.is_boss(es[1]) and XTianqiSkills.main_of(lg, a, sk, null, es) == es[1], [XTianqiCombat.is_boss(es[1]), v])
	es[1].horseman = {}
	# start_turns 开战清 _mains
	XTianqiSkills._mains[a] = {SKILL: es[0]}
	XTianqiSkills.start_turns([a], es)
	_check("start_turns_clears_mains", XTianqiSkills._mains.is_empty())
	# 敌人：照单体招点名，结果在我方活人里
	var e: XEnemy = es[0]
	var foes: Array = lg.alive(lg.actors)
	var got = XTianqiSkills.main_of(lg, e, sk, null, foes)
	_check("pick_enemy_in_party", got != null and foes.has(got), got)
	_check("pick_enemy_chosen", XTianqiSkills.main_of(lg, e, sk, foes[3], foes) == foes[3])
	lg.end_battle(0)
	# 真实四骑士首领（勇者、莉co、混子、小镇做题家）与援军小怪同场：援军更脆且排在前面，默认主目标必须是骑士首领本人
	var hm_bad := []
	for line in ["death", "war", "plague", "famine"]:
		var hs := _state()
		hs.flags.tianqi["line"] = line
		XTianqiLine.progress(line, hs)["stage"] = XTianqiLine.stage_done(line)
		if not XTianqiHorsemen.prepare(line, hs, "body"):
			hm_bad.append([line, "prepare_failed"])
			continue
		var hlg := XBattleLogic.new()
		hlg.setup(int(XTianqiLine.data(line).shell_troop), hs)
		var ha: XActor = hs.actor(XIAOYAO)
		ha.change_level(99)
		var kn: XEnemy = null
		var adds := []
		for en in hlg.enemies:
			en.hidden = false
			if bool(en.horseman.get("knight", false)):
				kn = en
			else:
				adds.append(en)
		if adds.is_empty():  # 死亡骑士本体战无开场援军槽，用真实援军数据补一只同场小怪
			var add_e := XEnemy.new()
			var shell_add := int(XTianqiHorsemen.data().get("shell_enemy", {}).get("add", 2))
			add_e.setup_horseman(shell_add, XTianqiHorsemen._add_rec(shell_add, line, str(hs.flags.tianqi.get("difficulty", "jianxian"))))
			adds.append(add_e)
		kn.add_param(5, 50000.0)
		kn.param_refresh()
		for ad in adds:
			ad.add_param(5, -float(ad.param(5)) + 1.0)
			ad.param_refresh()
		var htargets: Array = adds + [kn]
		var dmg_kn := float(XDamage.calculate(sk, ha, kn, {"preview": true, "vars": hlg.vars()}).get("value", 0.0))
		var dmg_ad := float(XDamage.calculate(sk, ha, adds[0], {"preview": true, "vars": hlg.vars()}).get("value", 0.0))
		var picked = XTianqiSkills.main_of(hlg, ha, sk, null, htargets)
		if not (kn != null and XTianqiCombat.is_boss(kn) and adds.all(func(x): return not XTianqiCombat.is_boss(x)) and dmg_ad > dmg_kn and picked == kn):
			hm_bad.append([line, kn.display_name() if kn != null else "null", XTianqiCombat.is_boss(kn), dmg_kn, dmg_ad, picked.display_name() if picked != null else "null"])
		hlg.end_battle(0)
	_check("pick_default_horsemen_boss_first", hm_bad.is_empty(), hm_bad)
	# 西游档：仍走原 XZhenqi.is_boss_enemy 的 <boss> 备注判断
	var xs := _state(false)
	var xlg := XBattleLogic.new()
	xlg.setup(2, xs)
	var xa: XActor = xs.actor(XIAOYAO)
	xa.change_level(99)
	var xes: Array = xlg.alive(xlg.enemies)
	xes[0].add_param(5, 5000.0)
	xes[0].param_refresh()
	xes[1].add_param(5, 5000.0)
	xes[1].param_refresh()
	var xrec: Dictionary = xes[1].data().duplicate(true)
	xrec.note = str(xrec.get("note", "")) + "\n<boss>"
	xes[1].horseman = {"rec": xrec, "knight": false}
	var xsk := XDB.rec("Skills", SKILL)
	_check("pick_default_xiyou_boss_note", not XTianqi.active(xs) and XZhenqi.is_boss_enemy(xes[1]) and XTianqiSkills.main_default(xlg, xa, xsk, xes) == xes[1],
		[XZhenqi.is_boss_enemy(xes[1]), XTianqiSkills.main_default(xlg, xa, xsk, xes)])
	xes[1].horseman = {}
	xlg.end_battle(0)


func _action() -> void:
	_inject()
	var s := _state()
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var a: XActor = s.actor(XIAOYAO)
	a.change_level(99)
	a.mp = a.mmp
	var sk := _steady(XDB.rec("Skills", SKILL))
	var es: Array = lg.alive(lg.enemies)
	for t in es:
		t.add_param(0, 10000000.0)  # 加厚：一下打不死，比得出主副
		t.param_refresh()
		t.hp = t.mhp
	var hp0: Array = es.map(func(t): return t.hp)
	lg.execute(a, sk, es[1])
	_check("execute_sets_main", XTianqiSkills.main_target(a, SKILL) == es[1])
	var lost: Array = []
	for i in es.size():
		lost.append(float(hp0[i]) - float(es[i].hp))
	_check("execute_main_hits_harder", lost[1] > 0.0 and lost[0] > 0.0 and lost[1] > lost[0] * 1.5 and lost[1] > lost[2] * 1.5 and is_equal_approx(lost[0], lost[2]), lost)
	XTianqiSkills.clear_main(a)
	# act 收尾清掉
	for t in es:
		t.hp = t.mhp
	a.mp = a.mmp
	lg.act(a, sk, es[2])
	_check("act_clears_main", XTianqiSkills.main_target(a, SKILL) == null)
	# T643（修 T642 P2-1）：_forced_run 收尾清掉 _mains
	for t in es:
		t.hp = t.mhp
	a.mp = a.mmp
	lg._forced_run(a, sk, es[1], a)
	_check("forced_run_clears_main", XTianqiSkills.main_target(a, SKILL) == null)
	# T643（修 T642 P2-1）：_cast_run 复原本次写入的 _mains（无外层时不残留；有外层同号记录时恢复原值）
	for t in es:
		t.hp = t.mhp
	XTianqiSkills.clear_main(a)
	XTianqiSkills._cast_run(lg, a, sk, es)
	_check("cast_run_no_leak", not XTianqiSkills._mains.has(a))
	XTianqiSkills._mains[a] = {SKILL: es[2]}
	XTianqiSkills._cast_run(lg, a, sk, [es[0], es[1]])
	_check("cast_run_restores_prev", XTianqiSkills.main_target(a, SKILL) == es[2])
	XTianqiSkills.clear_main(a)
	# 追加释放：同一次行动已定的主目标还在就沿用；不在就重定
	XTianqiSkills._mains[a] = {999: es[2]}
	var snap1 := XTianqiSkills._cast_main(lg, a, sk, es)
	_check("cast_keeps_main", XTianqiSkills.main_target(a, SKILL) == es[2])
	XTianqiSkills._cast_main_restore(snap1)
	XTianqiSkills.clear_main(a)
	XTianqiSkills._mains[a] = {999: s.actor(LVSIJI)}
	var snap2 := XTianqiSkills._cast_main(lg, a, sk, es)
	_check("cast_redecides_main", es.has(XTianqiSkills.main_target(a, SKILL)))
	XTianqiSkills._cast_main_restore(snap2)
	XTianqiSkills.clear_main(a)
	# 不分主副的招 execute 不记
	var plain := _steady(XDB.rec("Skills", 161))
	lg.execute(a, plain, es[0])
	_check("plain_no_main", not XTianqiSkills._mains.has(a) or XTianqiSkills.main_target(a, 161) == null)
	lg.end_battle(0)
	_check("finish_clears", XTianqiSkills._mains.is_empty())


func _smart_ai() -> void:
	_inject()
	var s := _state()
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var a: XActor = s.actor(XIAOYAO)
	a.change_level(99)
	var sk := XDB.rec("Skills", SKILL)
	var es: Array = lg.alive(lg.enemies)
	for t in es:
		t.hp = t.mhp
	var ai := XSmartAI.new(lg, a)
	var sub_dmg := ai.expected_damage(a, es[0], sk) * XTianqiSkills.sub_ratio(a, es[0], sk)
	es[0].hp = maxf(1.0, floorf(sub_dmg * 0.5))  # 副伤已经打得死：不该挑它当主目标
	for i in range(1, es.size()):   # T900：统一预览默认开，估伤是正式值，满血也扛不住副伤会让挑谁都一样；其余的给到主伤也打不死
		es[i].hp = maxf(es[i].mhp, ceilf(ai.expected_damage(a, es[i], sk) * 2.0))
	_check("ai_foes_not_saturated", es.size() > 1 and sub_dmg >= es[0].hp and es.slice(1).all(func(t): return ai.expected_damage(a, t, sk) < t.hp), [sub_dmg, es.map(func(t): return t.hp)])
	ai = XSmartAI.new(lg, a)
	var ctx := {"friends": lg.actors, "foes": es, "urgent": false, "longFight": false, "damageScale": ai.expected_damage(a, es[1], sk)}
	ai.context = ctx
	var r: Dictionary = ai.score_candidate(sk, false, ctx)
	_check("ai_main_picked", r.target != null and es.has(r.target) and r.target != es[0], [r.target, es])
	XTianqiSkills.MAIN_SUB = false
	var ai2 := XSmartAI.new(lg, a)
	ai2.context = ctx
	var r2: Dictionary = ai2.score_candidate(sk, false, ctx)
	XTianqiSkills.MAIN_SUB = true
	_check("ai_off_all_target", r2.target == null and float(r2.score) > float(r.score), [r2.score, r.score])
	# T643（修 T642 P2-2）：同号道具不进主副分算（splits 为假且 score_candidate item=true 时 target 为 null）
	var fake_item := {"id": SKILL, "name": "同号道具", "itypeId": 1, "scope": 2, "hitType": 0, "successRate": 100,
		"damage": {"type": 1, "elementId": 0, "formula": "XTianqiSkills.formula(a,b,%d)" % SKILL, "variance": 0, "critical": false}, "effects": []}
	var ri: Dictionary = ai.score_candidate(fake_item, true, ctx)
	_check("same_id_item_no_split", not XTianqiSkills.splits(fake_item) and ri.target == null, [XTianqiSkills.splits(fake_item), ri.target])
	lg.end_battle(0)


func _edges() -> void:
	XTianqiSkills.reload_table()
	var s := _state()
	var sk := XDB.rec("Skills", SKILL)
	_check("no_sub_no_split", not XTianqiSkills.splits(sk))
	_inject()
	_check("split_on", XTianqiSkills.splits(XDB.rec("Skills", SKILL)))
	_check("single_scope_no_split", not XTianqiSkills.splits({"id": SKILL, "scope": 1}))
	# T643（修 T642 P2-2）：actor_only 装备全体招（662 火海）在敌方 foe_skill 下必须不分主副（formula 非 XTianqiSkills.formula）
	XTianqiSkills.spec(662).damage["sub_coef"] = 1.0
	_check("foe_actor_only_no_split", XTianqiSkills.splits(XDB.rec("Skills", 662)) and not XTianqiSkills.splits(XDB.foe_skill(662)),
		[XTianqiSkills.splits(XDB.rec("Skills", 662)), XTianqiSkills.splits(XDB.foe_skill(662))])
	# 同号无 stypeId 的道具记录不分主副
	_check("item_no_stype_no_split", not XTianqiSkills.splits({"id": SKILL, "itypeId": 1, "scope": 2, "damage": {"formula": "XTianqiSkills.formula(a,b,%d)" % SKILL}}))
	XTianqiSkills.MAIN_SUB = false
	_check("switch_off", not XTianqiSkills.splits(XDB.rec("Skills", SKILL)))
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var a: XActor = s.actor(XIAOYAO)
	var es: Array = lg.alive(lg.enemies)
	_check("switch_off_no_main", XTianqiSkills.set_main(lg, a, XDB.rec("Skills", SKILL), es[1], es) == null)
	XTianqiSkills._mains[a] = {SKILL: es[1]}
	_check("switch_off_full", is_equal_approx(XTianqiSkills.formula(a, es[0], XDB.rec("Skills", SKILL)), XTianqiSkills.formula(a, es[1], XDB.rec("Skills", SKILL))))
	XTianqiSkills.MAIN_SUB = true
	lg.end_battle(0)
	# 西游档：同一份表（还写着 sub_coef）也不分
	_state(false)
	_check("xiyou_no_split", not XTianqiSkills.splits(XDB.rec("Skills", SKILL)) and not XTianqiSkills.splits({"id": SKILL, "scope": 2}))
	XTianqiSkills.reload_table()


func _ui() -> void:
	_inject()
	var s := _state()
	var scene := XBattleScene.new()
	scene.setup(2, true, false, XDB.map(5))
	add_child(scene)
	for i in 30:
		await get_tree().physics_frame
	var lg: XBattleLogic = scene.logic
	var a: XActor = lg.actors[0]
	var es: Array = lg.alive(lg.enemies)
	var sk := XDB.rec("Skills", SKILL)
	var res := [null, false]
	var go := func():
		res[0] = await scene._pick_target(sk, a)
		res[1] = true
	go.call()
	for i in 3:
		await get_tree().physics_frame
	_check("ui_enemy_mode", scene._target_mode == "enemy" and scene._target_prey and scene._target_group.size() == es.size(), [scene._target_mode, scene._target_prey, scene._target_group.size()])
	scene._picked.emit(es[1])
	for i in 3:
		await get_tree().physics_frame
	_check("ui_returns_main", res[1] and res[0] == es[1], res)
	_check("ui_reset", scene._target_mode == "" and not scene._target_prey)
	# 攻击指令（不强制确认）也要选主目标
	res = [null, false]
	var go2 := func():
		res[0] = await scene._pick_target(sk, a, false)
		res[1] = true
	go2.call()
	for i in 3:
		await get_tree().physics_frame
	_check("ui_unforced_still_picks", scene._target_mode == "enemy")
	scene._picked.emit(es[2])
	for i in 3:
		await get_tree().physics_frame
	_check("ui_unforced_returns_main", res[1] and res[0] == es[2], res)
	# 没写副系数：照旧全体确认，返回行动者自己
	XTianqiSkills.reload_table()
	res = [null, false]
	var go3 := func():
		res[0] = await scene._pick_target(XDB.rec("Skills", SKILL), a)
		res[1] = true
	go3.call()
	for i in 3:
		await get_tree().physics_frame
	_check("ui_plain_no_prey", scene._target_mode == "enemy" and not scene._target_prey)
	scene._picked.emit(es[1])
	for i in 3:
		await get_tree().physics_frame
	_check("ui_plain_returns_user", res[1] and res[0] == a, res)
	lg.end_battle(1)
	scene.queue_free()
	for i in 3:
		await get_tree().physics_frame
