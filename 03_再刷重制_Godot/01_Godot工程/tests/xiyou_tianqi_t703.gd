extends Node
## T703（Kyo 12-05，T699 诊断）：天启篇饿狼星空
## 一、伽马射线暴 10261 Kyo 12-05 定保持 T643 的主 30／副 15（不改表；本测试守住这一点），单段含档 ≤11；
## 二、智能选招：「模式：拳一」10262 只在认真一拳 10263 会且没用过、TP 够两招、而且试算下一动确实选认真一拳时有铺垫分，
##     选了模式后下一动放认真一拳；条件不满足、开关关、天启篇智能 AI 分支关（西游档同路）时照旧恒 0 分不放。
##     R1（小A 核 P1-1／P1-2）：认真一拳被封印、七印限时只剩一次、60～70% 血带药下一动会改吃药时不铺垫。
## 三、R1（Kyo 12-05）：天启篇琦玉模式持续到饿狼的下一次行动、跨回合不关，那次行动结束就关；开关关回到回合结束关。
##     R2（小A 核 P1-3／P2-1）：防御也算一次行动、结束关模式；跨回合试算推进七印寂静，单数回合不空开模式。

const T541 = preload("res://tests/xiyou_t541_equip_skills.gd")
const Kit := preload("res://tests/lib/tq_save_kit.gd")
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
	XEnemy.measure_hp_mult = 1e6  # T870（小A P2-2）：能力值上限会把加的血夹掉，木桩被打死后智能选招全返空
	foe.add_param(0, 1.0e10)
	foe.param_mark_dirty()
	foe.param_refresh()
	foe.recover_all()
	return [s, lg, g, foe]


func _unit(a, b, id: int) -> float:
	return XTianqiSkills._formula(a, b, XDB.rec("Skills", id), {"kind": "测", "damage": {"stats": {"atk": 1}, "coef": 1}})


func _run() -> void:
	var kit := Kit.new("xiyou_tianqi_t703")  # T878：本机开着测试模式时技能升满，silence_next_even_no_mode 会红；存档、设置、测试模式都隔开
	XTianqi.JOIN_GIFTS = false
	XMessageBox.auto = true
	seed(20261205)
	XTianqiSkills.reload_table()
	_h = T541.new()
	_test_gamma()
	_test_smart_ai()
	XState.current = null
	_h.free()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 一、伽马射线暴保持 T643 落表：每段 主 (物攻＋魔攻)×2、副 ×1（×3 段 ×2.5 纸面 30／15），单段含档 ≤ 上限，主副分算开着
func _test_gamma() -> void:
	var d: Dictionary = XTianqiSkills.spec(10261).get("damage", {})
	var st: Dictionary = d.get("stats", {})
	var w := float(st.get("atk", 0)) + float(st.get("mat", 0)) + float(st.get("mhp", 0)) * 25.0
	var main_paper := float(d.get("coef", 0)) * w * 3.0 * 2.5
	var sub_paper := float(d.get("sub_coef", 0)) * w * 3.0 * 2.5
	var stp := _setup()
	_check("gamma_kept_30_15", is_equal_approx(main_paper, 30.0) and is_equal_approx(sub_paper, 15.0) and XTianqiSkills.splits(XDB.rec("Skills", 10261)),
		{"stats": st, "coef": d.get("coef"), "sub_coef": d.get("sub_coef"), "main": main_paper, "sub": sub_paper})
	var lg: XBattleLogic = stp[1]
	var g: XActor = stp[2]
	var foe: XBattler = stp[3]
	XTianqiBase.STAT_FOLD = false  # T870：单段上限按卡面系数量，双攻折算不算进去
	var per_hit := XTianqiSkills.formula(g, foe, XDB.rec("Skills", 10261)) / maxf(1e-9, _unit(g, foe, 10261))
	XTianqiBase.STAT_FOLD = true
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
	XGarou.TQ_SAITAMA_NEXT_ACTION = false  # 旧规则（回合结束关）：只有一动时不放模式
	var p_single := _mode_profile(lg, g)
	var pick_single := XSmartAI.choose(lg, g, false, false)
	XGarou.TQ_SAITAMA_NEXT_ACTION = true
	_check("no_extra_action_no_mode_legacy", p_single.is_empty() and int(pick_single.get("skill", {}).get("id", 0)) != XGarou.MODE,
		{"profile": p_single, "pick": pick_single.get("skill", {}).get("id")})
	# 跨回合（R1）：这回合只有一动也能开模式，下回合的一动放认真一拳（试算时其余冷却先过一回合：2→1，仍在冷却）
	var p_cross := _mode_profile(lg, g)
	_check("single_action_cross_turn_profile", p_cross.get("followupSkill", 0) == XGarou.SERIOUS and not XGarou.saitama, p_cross)
	# 下回合伽马射线暴就转好（冷却 1→0）：下一动会选伽马，不铺垫
	g.cooldowns[10261] = 1.0
	var p_gamma_next := _mode_profile(lg, g)
	_cool_others(g)
	_check("cross_turn_gamma_ready_next_no_mode", p_gamma_next.is_empty(), p_gamma_next)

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

	# 伽马射线暴能放（主 30＋副目标）：不是合适时机，不铺垫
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
	g.tp = float(lg.skill_cost(g, XDB.rec("Skills", XGarou.MODE)).tp) + float(lg.skill_cost(g, XDB.rec("Skills", XGarou.SERIOUS)).tp) - 1.0   # T900：功能招按等级省消耗，差 1 点不够两招（原写死 98）
	_check("tp_short_by_one", g.tp > 90.0 and g.tp <= 99.0, g.tp)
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

	# R1 P1-2：认真一拳被单技能封印 → 开了模式也放不出，不铺垫（试算视图里 legal 全链会拦）
	var cls: Dictionary = g.class_data()
	var seal := {"code": XBattler.TRAIT_SKILL_SEAL, "dataId": XGarou.SERIOUS, "value": 1.0}
	cls.traits.append(seal)
	var p_seal := _mode_profile(lg, g)
	cls.traits.erase(seal)
	var p_unseal := _mode_profile(lg, g)
	_check("sealed_serious_no_mode", p_seal.is_empty() and not p_unseal.is_empty(), {"seal": p_seal, "unseal": p_unseal})
	# R1 P1-2：七印限时同回合再动——模式用掉最后一次技能次数，下一动只能普攻，不铺垫；还剩两次时照常
	var cap := int(XTianqiQiyinRule.param("exam").get("skills_per_turn", 5))
	lg.set_meta(XTianqiQiyinRule.META, {"rule": "exam", "silent": false, "skills_used": cap - 1, "queue": [], "side_bonus": ""})
	var p_exam_last := _mode_profile(lg, g)
	var used_after := int(XTianqiQiyinRule.fight(lg).skills_used)
	lg.get_meta(XTianqiQiyinRule.META).skills_used = cap - 2
	var p_exam_two := _mode_profile(lg, g)
	lg.remove_meta(XTianqiQiyinRule.META)
	_check("exam_last_slot_no_mode", p_exam_last.is_empty() and not p_exam_two.is_empty() and used_after == cap - 1,
		{"last": p_exam_last, "two": p_exam_two, "restored": used_after, "cap": cap})

	# R1 P1-1：60～70% 血、背包有秘制治疗药水（412），本回合再动：要么不开模式，要么开了下一动就放认真一拳（不能开了改吃药）
	var inconsistent := []
	for pct in [0.6, 0.65, 0.7]:
		lg.current_order.clear()
		lg.current_order.append(g)
		g.cooldowns.clear()
		_cool_others(g)
		XGarou.saitama = false
		g.tp = 100.0
		g.hp = g.mhp * pct
		(stp[0] as XState).gain_item(412, 3)
		var a1 := XSmartAI.choose(lg, g)
		var i1 := int(a1.get("skill", {}).get("id", 0))
		var i2 := 0
		if i1 == XGarou.MODE:
			lg.act(g, XDB.rec("Skills", XGarou.MODE), g)
			i2 = int(XSmartAI.choose(lg, g).get("skill", {}).get("id", 0))
		print("T703_HP_POTION=", JSON.stringify({"hp": pct, "first": i1, "second": i2, "cands": a1.get("candidates", []).map(func(c): return [c.id, c.item, c.score])}))
		if i1 == XGarou.MODE and i2 != XGarou.SERIOUS:
			inconsistent.append([pct, i1, i2])
	g.recover_all()
	XGarou.saitama = false
	_check("hp_potion_mode_consistent", inconsistent.is_empty(), inconsistent)
	lg.end_battle(0)
	_test_cross_turn()


## 三、跨回合：开模式→回合结束仍开→下回合放别的招，结束就关；开模式→跨回合→认真一拳能用；开关关照原版回合结束关
func _test_cross_turn() -> void:
	var stp := _setup()
	var lg: XBattleLogic = stp[1]
	var g: XActor = stp[2]
	var foe: XBattler = stp[3]
	var mode := XDB.rec("Skills", XGarou.MODE)
	lg.start_turn()
	g.tp = 200.0
	lg.act(g, mode, g)
	var on1 := XGarou.saitama
	lg.turn_end_battler(g, [])
	lg.end_turn()
	lg.start_turn()
	var kept := XGarou.saitama
	var can := lg.can_use(g, XDB.rec("Skills", XGarou.SERIOUS))
	lg.act(g, XDB.rec("Skills", 10259), foe)
	var off_after_other := not XGarou.saitama
	lg.turn_end_battler(g, [])
	lg.end_turn()
	_check("cross_turn_kept_until_next_action", on1 and kept and can and off_after_other, {"on": on1, "kept": kept, "can": can, "off": off_after_other})
	# 开关关：回合结束就关（原版）
	XGarou.TQ_SAITAMA_NEXT_ACTION = false
	lg.start_turn()
	g.cooldowns.clear()
	g.tp = 200.0
	lg.act(g, mode, g)
	var on2 := XGarou.saitama
	lg.turn_end_battler(g, [])
	lg.end_turn()
	XGarou.TQ_SAITAMA_NEXT_ACTION = true
	_check("legacy_turn_end_clears", on2 and not XGarou.saitama, {"on": on2, "after": XGarou.saitama})
	# 卡面：天启篇模式卡不再写「本回合」「回合结束时关闭」
	var note := str(XDB.rec("Skills", XGarou.MODE).get("note", ""))
	_check("mode_card_next_action", note.contains("下次行动可使用认真一拳；该次行动结束后关闭（跨回合保留）") and not note.contains("回合结束时关闭") and not note.contains("本回合"), note)

	# R2（小A 核 P1-3）：天启篇防御也算一次行动——开模式→下回合防御→关；中间隔着敌人的行动（施放帧是别人的）也一样
	g.cooldowns.clear()
	XGarou.saitama = false
	lg.start_turn()
	g.tp = 200.0
	lg.act(g, mode, g)
	var on3 := XGarou.saitama
	lg.turn_end_battler(g, [])
	lg.end_turn()
	lg.start_turn()
	lg.act(foe, foe.attack_skill(), g)
	var kept3 := XGarou.saitama
	lg.act(g, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), g)
	var off_guard := not XGarou.saitama
	lg.turn_end_battler(g, [])
	lg.end_turn()
	_check("guard_closes_mode", on3 and kept3 and off_guard, {"on": on3, "kept_after_enemy": kept3, "off_after_guard": off_guard})
	# 开关关（照原版）：防御不开饿狼施放帧，模式留到回合结束
	XGarou.TQ_SAITAMA_NEXT_ACTION = false
	g.cooldowns.clear()
	lg.start_turn()
	g.tp = 200.0
	lg.act(g, mode, g)
	lg.act(g, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), g)
	var legacy_guard_kept := XGarou.saitama
	lg.turn_end_battler(g, [])
	lg.end_turn()
	XGarou.TQ_SAITAMA_NEXT_ACTION = true
	_check("legacy_guard_keeps_mode_until_turn_end", legacy_guard_kept and not XGarou.saitama, {"kept": legacy_guard_kept, "after": XGarou.saitama})

	# R2（小A 核 P2-1）：七印寂静——单数回合只有一动，下回合双数沉默放不了认真一拳，不空开模式；
	# 双数回合的下一回合是单数（不沉默）照常；本回合再动（单数回合不沉默）照常；试算后七印状态原样还原
	g.cooldowns.clear()
	_cool_others(g)
	XGarou.saitama = false
	g.tp = 100.0
	g.recover_all()
	lg.set_meta(XTianqiQiyinRule.META, {"rule": "silence", "silent": false, "skills_used": 0, "queue": [], "side_bonus": ""})
	lg.current_order.clear()
	lg.turn = 3
	var p_odd := _mode_profile(lg, g)
	var silent_after := bool(XTianqiQiyinRule.fight(lg).silent)
	lg.turn = 4  # 假装这一回合不沉默（只看下回合 5 单数）
	var p_even_next_odd := _mode_profile(lg, g)
	lg.turn = 3
	lg.current_order.append(g)
	var p_odd_same := _mode_profile(lg, g)
	lg.current_order.clear()
	lg.remove_meta(XTianqiQiyinRule.META)
	_check("silence_next_even_no_mode", p_odd.is_empty() and not silent_after and not p_even_next_odd.is_empty() and not p_odd_same.is_empty(),
		{"odd": p_odd, "restored_silent": silent_after, "even_next_odd": p_even_next_odd, "odd_same_turn": p_odd_same})
	lg.end_battle(0)
