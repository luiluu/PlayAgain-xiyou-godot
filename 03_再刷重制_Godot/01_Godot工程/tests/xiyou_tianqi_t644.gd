extends Node
## T644（T628 v1.1 第七节 K-D；Kyo 12-01 事项 125 第六节第 3、4、5、7 件）：skill_rework.json tune.T644 四处改型专项。
## 一、徐凤年剑九 9995：冷却 6、不挂剑竭 10833（放完能动）、八段×物攻75%、斩杀翻倍保留；徐凤年 1 号普攻＝物攻3＋生命上限1%（actors.152.attack1），别人照物攻×1；
## 二、甚尔释魂刀 10218：冷却 3、两段（XToji.shihun_hits）、每段 物攻3＋生命上限1%，冷却中攻击指令不可用；
## 三、米拉黑日焚界 10151：Warmup 1（开战预热 1 回合）、四段、每段 物攻3＋魔攻1、卡面准备时间 1 回合；
## 四、拳一普通一拳 9934：随机两敌不动、每拳物攻2；
## 五、回退 XTianqiBase.TUNE_T644＝false＋reload_table() 回 D287（剑九冷却 99＋剑竭、释魂刀一段无冷却、Warmup 2、每拳物攻3＋生命1%、普攻物攻×1）；
## 六、西游档零改动（cards_on 关：剑九照 XXufeng 西游档、释魂刀一段、1 号普攻物攻×4）。

const T541 = preload("res://tests/xiyou_t541_equip_skills.gd")
const XU := 152
const TOJI := 171
const MIRA := 168
const QUAN := 163
var results: Array = []
var _h


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


## 同一角色、同一目标下「物攻×1」的单位伤害（同吃等级缩放、角色条件、单段上限），拿来比系数
func _unit(a, b, id: int) -> float:
	return XTianqiSkills._formula(a, b, XDB.rec("Skills", id), {"kind": "测", "damage": {"stats": {"atk": 1}, "coef": 1}})


func _ratio(a, b, id: int) -> float:
	return XTianqiSkills.formula(a, b, XDB.rec("Skills", id)) / maxf(1e-9, _unit(a, b, id))


## 每人单开一档：炼狱（超强者要地狱及以上才能上场）、出战栏 5 格只放这一人、81 级，木桩战斗
func _setup(id: int) -> Array:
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
	a.change_level(81)
	a.refresh_passive()
	a.recover_all()
	var lg: XBattleLogic = _h._make_dummy_battle(s, 2, "0000000000000644")
	return [s, lg, a, lg.enemies[0]]


## 回退段看徐凤年的普攻规格：取一个徐凤年角色对象（只读表，不进战斗）
func _xu_dummy() -> XActor:
	return XState.current.actor(XU)


func _note(id: int) -> String:
	return str(XDB.rec("Skills", id).get("note", ""))


func _run() -> void:
	XTianqi.JOIN_GIFTS = false
	XMessageBox.auto = true
	seed(20261201)
	XTianqiSkills.reload_table()
	_h = T541.new()
	_check("default_on", XTianqiBase.TUNE_T644 and XTianqiSkills.cards_flag())
	var st := _setup(XU)
	var lg: XBattleLogic = st[1]
	var xu: XActor = st[2]
	var e: XBattler = st[3]
	_check("cards_on", XTianqiSkills.cards_on() and lg.actors.has(xu), lg.actors.size())
	# 一、剑九
	var j9 := XDB.rec("Skills", 9995)
	_check("j9_cooldown6", str(j9.get("meta", {}).get("Cooldown", "")).strip_edges() == "6" and int(j9.get("yepEffects", 0)) == 8, [j9.get("meta", {}).get("Cooldown"), j9.get("yepEffects")])
	_check("j9_no_stun_spec", (XTianqiSkills.spec(9995).get("self_states", [10833]) as Array).is_empty())
	_check("j9_coef_75", is_equal_approx(_ratio(xu, e, 9995), 0.75), _ratio(xu, e, 9995))
	var full := XTianqiSkills.formula(xu, e, j9)
	e.hp = e.mhp * 0.25
	var exe := XTianqiSkills.formula(xu, e, j9)
	e.hp = e.mhp
	_check("j9_execute_double", full > 0.0 and is_equal_approx(exe, full * 2.0), [full, exe])
	var desc9 := _note(9995)
	_check("j9_card", desc9.contains("物理攻击×75%") and desc9.contains("冷却：6回合") and not desc9.contains("只能用一次") and not desc9.contains("不能动"), desc9)
	xu.recover_all()
	var logs9: Array = lg.act(xu, j9, e)
	var hits9 := logs9.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("target"), e))
	_check("j9_cast", hits9.size() == 8 and not xu.is_state_affected(10833) and lg.can_move(xu) and xu.cooldown_left(9995) == 6 and not lg.can_use(xu, j9),
		{"hits": hits9.size(), "states": xu.state_ids, "move": lg.can_move(xu), "cd": xu.cooldown_left(9995)})
	for i in 6:
		xu.update_cooldowns()
	_check("j9_repeatable", xu.cooldown_left(9995) == 0 and lg.can_use(xu, j9), xu.cooldown_left(9995))
	# 徐凤年普攻进常规档；别人（拳一）1 号普攻照物攻×1
	var atk1 := XDB.rec("Skills", 1)
	var want_xu := (3.0 * xu.atk + 0.01 * xu.mhp) / xu.atk
	var got_xu := XTianqiSkills.attack1_formula(xu, e, atk1) / maxf(1e-9, _unit(xu, e, 1))
	_check("xu_attack1", XTianqiSkills.attack1_applies(atk1, xu) and absf(got_xu - want_xu) < 1e-6, [got_xu, want_xu])
	_check("xu_attack1_formal_eq_preview", is_equal_approx(float(XFormulaExecution.run_item(atk1, xu, e, {}).value), XTianqiSkills.attack1_formula(xu, e, atk1)))

	lg.end_battle(0)
	# 二、释魂刀
	st = _setup(TOJI)
	lg = st[1]
	var toji: XActor = st[2]
	e = st[3]
	for sh in XToji.SHAPES:
		toji.remove_state(sh)
	toji.add_state(XToji.SHAPES[2])
	var shk := XDB.rec("Skills", 10218)
	_check("shihun_attack_cmd", toji.attack_skill_id() == 10218, toji.attack_skill_id())
	_check("shihun_cooldown3", str(shk.get("meta", {}).get("Cooldown", "")).strip_edges() == "3" and XToji.shihun_hits() == 2, shk.get("meta", {}).get("Cooldown"))
	var want_s := (3.0 * toji.atk + 0.01 * toji.mhp) / toji.atk
	_check("shihun_coef", absf(_ratio(toji, e, 10218) - want_s) < 1e-6, [_ratio(toji, e, 10218), want_s])
	var nshk := _note(10218)
	_check("shihun_card", nshk.contains("攻击次数：2") and nshk.contains("冷却：3回合") and nshk.contains("每段 物理攻击×3＋生命上限×1%"), nshk)
	toji.recover_all()
	var logs_s: Array = lg.act(toji, shk, e)
	var hits_s := logs_s.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("target"), e) and int((x.get("skill", {}) as Dictionary).get("id", 0)) == 10218)
	_check("shihun_two_hits", hits_s.size() == 2 and toji.cooldown_left(10218) == 3 and not lg.can_use(toji, shk), {"hits": hits_s.size(), "cd": toji.cooldown_left(10218)})

	lg.end_battle(0)
	# 三、黑日焚界
	st = _setup(MIRA)
	lg = st[1]
	var mira: XActor = st[2]
	e = st[3]
	var hr := XDB.rec("Skills", 10151)
	var nhr := str(hr.get("note", ""))
	_check("mira_warmup1", str(hr.get("meta", {}).get("Warmup", "")).strip_edges() == "1" and nhr.contains("准备时间：1回合") and not nhr.contains("准备时间：2回合") and nhr.contains("攻击次数：4"), hr.get("meta", {}).get("Warmup"))
	_check("mira_4hits", int(hr.get("yepEffects", 0)) == 4, hr.get("yepEffects"))
	var want_m := (3.0 * mira.atk + 1.0 * mira.mat) / mira.atk
	_check("mira_coef", absf(_ratio(mira, e, 10151) - want_m) < 1e-6, [_ratio(mira, e, 10151), want_m])
	_check("mira_card", nhr.contains("准备1回合") and not nhr.contains("+50%"), nhr)

	lg.end_battle(0)
	# 四、普通一拳
	st = _setup(QUAN)
	lg = st[1]
	var quan: XActor = st[2]
	e = st[3]
	var p1 := XDB.rec("Skills", 9934)
	_check("quan_scope_random2", int(p1.get("scope", 0)) == 4, p1.get("scope"))
	_check("quan_coef2", is_equal_approx(_ratio(quan, e, 9934), 2.0), _ratio(quan, e, 9934))
	var atk1q := XDB.rec("Skills", 1)
	var got_q := XTianqiSkills.attack1_formula(quan, e, atk1q) / maxf(1e-9, _unit(quan, e, 1))
	_check("others_attack1_x1", is_equal_approx(got_q, 1.0) and XTianqiSkills.attack1_spec(quan) == XTianqiSkills.ATTACK1_SPEC, got_q)
	_check("quan_card", _note(9934).contains("每拳 物理攻击×2") and not _note(9934).contains("生命上限"), _note(9934))
	lg.end_battle(0)

	# 五、回退
	XTianqiBase.TUNE_T644 = false
	XTianqiSkills.reload_table()
	var st2 := _setup(QUAN)
	var lg2: XBattleLogic = st2[1]
	var quan2: XActor = st2[2]
	var e2: XBattler = st2[3]
	var o9 := XDB.rec("Skills", 9995)
	var ohr := XDB.rec("Skills", 10151)
	_check("rollback", str(o9.get("meta", {}).get("Cooldown", "")).strip_edges() == "99" and (XTianqiSkills.spec(9995).get("self_states", []) as Array).map(func(x): return int(x)) == [10833]
		and not XDB.rec("Skills", 10218).get("meta", {}).has("Cooldown") and XToji.shihun_hits() == 1
		and str(ohr.get("meta", {}).get("Warmup", "")).strip_edges() == "2" and int(ohr.get("yepEffects", 0)) == 3
		and absf(_ratio(quan2, e2, 9934) - (3.0 * quan2.atk + 0.01 * quan2.mhp) / quan2.atk) < 1e-6
		and XTianqiSkills.attack1_spec(_xu_dummy()) == XTianqiSkills.ATTACK1_SPEC,
		[o9.get("meta", {}).get("Cooldown"), XTianqiSkills.spec(9995).get("self_states"), XDB.rec("Skills", 10218).get("meta", {}).get("Cooldown"), ohr.get("meta", {}).get("Warmup"), ohr.get("yepEffects"), _ratio(quan2, e2, 9934)])
	lg2.end_battle(0)
	XTianqiBase.TUNE_T644 = true
	XTianqiSkills.reload_table()

	# 六、西游档零改动
	var s3: XState = _h._make_xiyou([XU, TOJI], 25)
	XState.current = s3
	_check("xiyou_cards_off", not XTianqiSkills.cards_on() and XToji.shihun_hits() == 1)
	var x9 := XDB.rec("Skills", 9995)
	var xs := XDB.rec("Skills", 10218)
	var xh := XDB.rec("Skills", 10151)
	_check("xiyou_unchanged", str(x9.get("meta", {}).get("Cooldown", "")).strip_edges() != "6" and not xs.get("meta", {}).has("Cooldown")
		and str(xh.get("meta", {}).get("Warmup", "")).strip_edges() == "2" and not XTianqiSkills.attack1_applies(XDB.rec("Skills", 1), s3.actor(XU)),
		[x9.get("meta", {}).get("Cooldown"), xs.get("meta", {}).get("Cooldown"), xh.get("meta", {}).get("Warmup")])
	XState.current = null
	_h.free()

	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
