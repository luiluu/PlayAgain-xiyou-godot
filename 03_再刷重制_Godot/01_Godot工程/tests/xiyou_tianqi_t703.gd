extends Node
## T703（Kyo 12-05「两样都改」，T699 诊断）：天启篇饿狼星空
## 一、伽马射线暴 10261 主 29.1／副 14.55（T628 v1.1 主 29；副 16 在附则 E 整数规则下凑不出，协调定 A），单段含档 ≤11；
## 二、智能选招：「模式：琦玉」10262 只在本回合后面还轮得到饿狼、认真一拳 10263 会且没用过、TP 够两招时有铺垫分，
##     选了模式后下一动放认真一拳；条件不满足、开关关、天启篇智能 AI 分支关（西游档同路）时照旧恒 0 分不放。

const T541 = preload("res://tests/xiyou_t541_equip_skills.gd")
var results: Array = []
var _h


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _setup() -> Array:
	var s := XTianqi.start_new_game(3, "lianyu", [173])
	XTianqi.take_pending()
	if not s.party.has(173):
		XTianqi._joining = true
		s.add_actor(173)
		XTianqi._joining = false
	var slots := [173]
	while slots.size() < XState.MAX_BATTLE_MEMBERS:
		slots.append(0)
	s.battle_slots = slots
	s.set_variable(20, 25)
	s.map_id = 4
	XState.current = s
	var g: XActor = s.actor(173)
	g.change_level(81)
	s.actor_advance[173] = 6
	XGarou.sync(g)
	g.refresh_passive()
	g.recover_all()
	var lg: XBattleLogic = _h._make_dummy_battle(s, 2, "0000000000000703")
	var foe: XBattler = lg.enemies[0]
	foe.add_param(0, 1.0e10)
	foe.param_mark_dirty()
	foe.param_refresh()
	foe.recover_all()
	return [s, lg, g, foe]


func _unit(a, b, id: int) -> float:
	return XTianqiSkills._formula(a, b, XDB.rec("Skills", id), {"kind": "测", "damage": {"stats": {"atk": 1}, "coef": 1}})


func _run() -> void:
	XTianqi.JOIN_GIFTS = false
	XMessageBox.auto = true
	seed(20261205)
	XTianqiSkills.reload_table()
	_h = T541.new()
	_test_gamma()
	_test_smart_ai()
	XState.current = null
	_h.free()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 一、伽马射线暴：游戏表主 3.88、副 1.94（×2.5 含档 9.7／4.85，×3 段 ×2.5 纸面 29.1／14.55），单段含档 ≤ 上限，主副分算开着
func _test_gamma() -> void:
	var d: Dictionary = XTianqiSkills.spec(10261).get("damage", {})
	var st: Dictionary = d.get("stats", {})
	var w := float(st.get("atk", 0)) + float(st.get("mat", 0)) + float(st.get("mhp", 0)) * 25.0
	var main_paper := float(d.get("coef", 0)) * w * 3.0 * 2.5
	var sub_paper := float(d.get("sub_coef", 0)) * w * 3.0 * 2.5
	var stp := _setup()
	_check("gamma_main_29_sub_14_55", is_equal_approx(main_paper, 29.1) and is_equal_approx(sub_paper, 14.55) and XTianqiSkills.splits(XDB.rec("Skills", 10261)),
		{"stats": st, "coef": d.get("coef"), "sub_coef": d.get("sub_coef"), "main": main_paper, "sub": sub_paper})
	var lg: XBattleLogic = stp[1]
	var g: XActor = stp[2]
	var foe: XBattler = stp[3]
	var per_hit := XTianqiSkills.formula(g, foe, XDB.rec("Skills", 10261)) / maxf(1e-9, _unit(g, foe, 10261))
	var cap := XTianqiBase.single_hit_cap(g, 10261)
	_check("gamma_single_hit_cap", per_hit > 0.0 and per_hit <= cap + 1e-6, {"per_hit_game": per_hit, "cap": cap})
	lg.end_battle(0)


func _mode_profile(lg: XBattleLogic, g: XActor) -> Dictionary:
	XActor.read_begin()
	var p := XSmartAI.new(lg, g).tq_garou_profile(XDB.rec("Skills", XGarou.MODE))
	XActor.read_end()
	return p


func _cool_others(g: XActor) -> void:
	for sid in [10260, 10261]:  # 核分裂重力拳、伽马射线暴冷却中：只剩核分裂可打（「合适时机」）
		g.cooldowns[sid] = 2.0


## 二、智能选招放模式：琦玉→认真一拳
func _test_smart_ai() -> void:
	var stp := _setup()
	var lg: XBattleLogic = stp[1]
	var g: XActor = stp[2]
	lg.start_turn()
	lg.current_order.clear()
	g.tp = 100.0
	_cool_others(g)
	var p_single := _mode_profile(lg, g)
	var pick_single := XSmartAI.choose(lg, g, false, false)
	_check("no_extra_action_no_mode", p_single.is_empty() and int(pick_single.get("skill", {}).get("id", 0)) != XGarou.MODE,
		{"profile": p_single, "pick": pick_single.get("skill", {}).get("id")})

	lg.current_order.append(g)  # 本回合再动（OTB 追加行动连排在后）
	var p_two := _mode_profile(lg, g)
	var pick1 := XSmartAI.choose(lg, g, false, false)
	var id1 := int(pick1.get("skill", {}).get("id", 0))
	_check("extra_action_profile", p_two.get("followupSkill", 0) == XGarou.SERIOUS and int(p_two.get("setupActions", -1)) == 0 and not XGarou.saitama,
		{"profile": p_two, "saitama_after_estimate": XGarou.saitama})
	_check("extra_action_picks_mode", id1 == XGarou.MODE, {"pick": id1, "candidates": pick1.get("candidates", []).map(func(c): return [c.id, c.score])})
	lg.act(g, XDB.rec("Skills", XGarou.MODE), g)
	var pick2 := XSmartAI.choose(lg, g, false, false)
	var id2 := int(pick2.get("skill", {}).get("id", 0))
	var p_after := _mode_profile(lg, g)
	_check("second_action_serious", XGarou.saitama and id2 == XGarou.SERIOUS and p_after.is_empty(),
		{"pick": id2, "saitama": XGarou.saitama, "candidates": pick2.get("candidates", []).map(func(c): return [c.id, c.score])})
	lg.end_turn()

	# 伽马射线暴能放（主 29.1＋副目标）：不是合适时机，不铺垫
	g.cooldowns.clear()
	lg.current_order.clear()
	lg.current_order.append(g)
	XGarou.saitama = false
	g.tp = 100.0
	var p_gamma := _mode_profile(lg, g)
	_check("gamma_ready_no_mode", p_gamma.is_empty(), p_gamma)

	# 条件不满足：TP 不够两招、认真一拳已用过、开关关、天启篇智能 AI 分支关（西游档走的同一条路）
	g.cooldowns.clear()
	_cool_others(g)
	lg.current_order.clear()
	lg.current_order.append(g)
	XGarou.saitama = false
	g.tp = 98.0
	var p_tp := _mode_profile(lg, g)
	g.tp = 100.0
	g.cooldowns[XGarou.SERIOUS] = 99.0
	var p_used := _mode_profile(lg, g)
	g.cooldowns.erase(XGarou.SERIOUS)
	XSmartAI.TQ_GAROU_SERIOUS = false
	var p_off := _mode_profile(lg, g)
	XSmartAI.TQ_GAROU_SERIOUS = true
	XSmartAI.o_tianqi_smart_ai = false
	var p_branch := _mode_profile(lg, g)
	XSmartAI.o_tianqi_smart_ai = true
	var p_back := _mode_profile(lg, g)
	_check("guards", p_tp.is_empty() and p_used.is_empty() and p_off.is_empty() and p_branch.is_empty() and not p_back.is_empty(),
		{"tp": p_tp, "used": p_used, "off": p_off, "branch": p_branch, "back": p_back})
	# 别的角色不进：拿别人的技能问恒空
	var other := XSmartAI.new(lg, g).tq_garou_profile(XDB.rec("Skills", 10259))
	_check("only_mode_skill", other.is_empty(), other)
	lg.end_battle(0)
