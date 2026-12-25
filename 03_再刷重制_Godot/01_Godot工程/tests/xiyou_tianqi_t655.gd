extends Node
## T655（天启篇 米拉被动「终焉王权」10164 改甲，Kyo 12-01 事项 125 选「甲，每种 +5% 最多 +15%」）：
## 1. 10164 卡面改甲（且剥离原版无 \c[1] 的旧效果行，不串出原版 ×2 文字）；
## 2. XMira.tq_battle_start 不再改动 10151 预热；XMira.tq_ops 在 XTianqiSkills.cards_on() 守卫内实现；
## 3. 黑龙形态下目标带物防崩解（2593）、魔防崩解（2594）、敏捷下降（buffs[6] < 0，含 10150 天坠翼击实打）每种 +5%，最多 +15%，
##    叠加多层敏捷下降仍算 1 种，其他减益与敏捷增益不算；与禁忌 10166 叠乘为 1.1 × 1.15 = 1.265；
## 4. 伤害加成总账（damage_ledger.json）module.tianqi_modules 已登记且运行期守卫 0 违规；
## 5. 只管天启篇，cards_on 关及西游档零改动（原版 10164 卡面与 XNumberBoost 结算 ×2 照旧）。

const T541 = preload("res://tests/xiyou_t541_equip_skills.gd")
const MIRA := 168
const EXPECTED_DESC := "效果：黑龙形态下，目标每带一种物防崩解、魔防崩解、敏捷下降，你对它的伤害 +5%（最多 +15%）"
var results: Array = []
var _h


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _mul_product(ops: Array, field: String) -> float:
	var p := 1.0
	for op in ops:
		if op is Dictionary and str(op.get("op", "")) == "mul" and str(op.get("field", "")) == field:
			p *= float(op.get("value", 1.0))
	return p


func _clear_target(e: XBattler) -> void:
	for sid in [XMira.DEBUFF_PDEF, XMira.DEBUFF_MDEF, XMira.WING_SLOW, 4]:
		if e.state_ids.has(sid):
			e.remove_state(sid)
	for i in e.buffs.size():
		e.buffs[i] = 0
		e.buff_turns[i] = 0
	e.param_mark_dirty()
	e.param_refresh()


func _dmg(sk: Dictionary, a: XBattler, b: XBattler) -> float:
	return float(XDamage.calculate(sk, a, b, {"variance": false, "critical": false}).value)


func _run() -> void:
	XTianqi.JOIN_GIFTS = false
	XMessageBox.auto = true
	seed(20261201)
	XTianqiSkills.reload_table()
	XTianqiLedger.reload_table()
	_h = T541.new()

	# 开炼狱档、81 级三阶米拉、木桩战斗
	var s := XTianqi.start_new_game(3, "lianyu", [MIRA])
	XTianqi.take_pending()
	if not s.party.has(MIRA):
		XTianqi._joining = true
		s.add_actor(MIRA)
		XTianqi._joining = false
	var slots := [MIRA]
	while slots.size() < XState.MAX_BATTLE_MEMBERS:
		slots.append(0)
	s.battle_slots = slots
	s.set_variable(20, 25)
	s.map_id = 4
	s.actor_advance[MIRA] = 3
	XState.current = s
	var mira: XActor = s.actor(MIRA)
	mira.change_level(81)
	for sk_id in [10148, 10149, 10150, 10151, 10161, 10164, 10166]:
		if not mira.skill_ids.has(sk_id):
			mira.learn_skill(sk_id)
	mira.refresh_passive()
	mira.recover_all()
	var lg: XBattleLogic = _h._make_dummy_battle(s, 2, "0000000000000655")
	var e: XBattler = lg.enemies[0]
	e.add_param(0, 1.0e9)
	e.param_mark_dirty()
	e.param_refresh()
	e.recover_all()

	# 1. 卡面检查（spec、note、XHelpCard 渲染结果）
	var sp := XTianqiSkills.spec(10164)
	var rec := XDB.rec("Skills", 10164)
	var note := str(rec.get("note", ""))
	_check("card_spec_and_note", XTianqiSkills.cards_on() and sp.get("desc", []) == [EXPECTED_DESC]
		and note.contains(EXPECTED_DESC) and not note.contains("准备回合减至1回合")
		and not note.contains("黑龙专属攻击伤害×2") and not note.contains("结算伤害×2"),
		{"desc": sp.get("desc"), "note": note})
	var help_rows := XHelpCard.content(rec)
	var help_text := "\n".join(help_rows.map(func(r): return str(r[0])))
	_check("card_help_rendered", help_text.contains("黑龙形态下，目标每带一种物防崩解、魔防崩解、敏捷下降，你对它的伤害 +5%（最多 +15%）")
		and not help_text.contains("准备回合减至1回合") and not help_text.contains("黑龙专属攻击伤害×2"),
		help_text)

	# 2. tq_battle_start 不再修改 10151 预热
	mira.warmups[10151] = 2
	XMira.tq_battle_start(mira)
	_check("tq_battle_start_no_warmup_change", int(mira.warmups.get(10151, -1)) == 2, mira.warmups.get(10151))
	mira.warmups.erase(10151)

	# 进黑龙形态
	lg._state_add(mira, XMira.DRAGON)
	_check("mira_dragon_ready", XMira.dragon(mira) and XMira.has(mira, 10164, 3), [XMira.dragon(mira), XMira.has(mira, 10164, 3)])

	# 3. 三种减益判定与倍率（普攻 1 不触发禁忌 10166，单看终焉王权 10164）
	var atk1 := XDB.rec("Skills", 1)
	var sk10148 := XDB.rec("Skills", 10148)
	var sk10150 := XDB.rec("Skills", 10150)

	_clear_target(e)
	_check("kinds_0_clean", XMira.tq_sovereignty_kinds(e) == 0 and is_equal_approx(_mul_product(XMira.tq_ops(atk1, mira, e), "finalMultiplier"), 1.0),
		[XMira.tq_sovereignty_kinds(e), XMira.tq_ops(atk1, mira, e)])

	# 仅物防崩解 2593
	e.add_state(XMira.DEBUFF_PDEF)
	_check("kinds_1_pdef_2593", XMira.tq_sovereignty_kinds(e) == 1 and is_equal_approx(_mul_product(XMira.tq_ops(atk1, mira, e), "finalMultiplier"), 1.05),
		[XMira.tq_sovereignty_kinds(e), XMira.tq_ops(atk1, mira, e)])

	# 仅魔防崩解 2594
	_clear_target(e)
	e.add_state(XMira.DEBUFF_MDEF)
	_check("kinds_1_mdef_2594", XMira.tq_sovereignty_kinds(e) == 1 and is_equal_approx(_mul_product(XMira.tq_ops(atk1, mira, e), "finalMultiplier"), 1.05),
		[XMira.tq_sovereignty_kinds(e), XMira.tq_ops(atk1, mira, e)])

	# 敏捷下降经真技能 10150 天坠翼击施加，T935 起落点是状态 10895「坠翼」（敏捷 −10%），不再压 buffs[6]
	_clear_target(e)
	mira.tp = 100.0
	mira.mp = mira.mmp
	mira.hp = mira.mhp
	lg.act(mira, sk10150, e)
	_check("kinds_1_agi_via_10150", int(e.buffs[XMira.DEBUFF_AGI_PARAM]) == 0 and e.state_ids.has(XMira.WING_SLOW) and XMira.tq_sovereignty_kinds(e) == 1
		and is_equal_approx(_mul_product(XMira.tq_ops(atk1, mira, e), "finalMultiplier"), 1.05),
		{"buffs": e.buffs, "kinds": XMira.tq_sovereignty_kinds(e), "ops": XMira.tq_ops(atk1, mira, e)})

	# 敏捷下降叠 2 层仍算 1 种
	e.buffs[XMira.DEBUFF_AGI_PARAM] = -2
	_check("kinds_agi_stacked_still_1", XMira.tq_sovereignty_kinds(e) == 1 and is_equal_approx(_mul_product(XMira.tq_ops(atk1, mira, e), "finalMultiplier"), 1.05),
		[XMira.tq_sovereignty_kinds(e), XMira.tq_ops(atk1, mira, e)])

	# 任意两种组合 → +10%
	var pairs_ok := true
	var pair_detail := []
	for comb in [[true, true, false], [true, false, true], [false, true, true]]:
		_clear_target(e)
		if comb[0]: e.add_state(XMira.DEBUFF_PDEF)
		if comb[1]: e.add_state(XMira.DEBUFF_MDEF)
		if comb[2]: e.buffs[XMira.DEBUFF_AGI_PARAM] = -1
		var k := XMira.tq_sovereignty_kinds(e)
		var m := _mul_product(XMira.tq_ops(atk1, mira, e), "finalMultiplier")
		pair_detail.append([comb, k, m])
		if k != 2 or not is_equal_approx(m, 1.10):
			pairs_ok = false
	_check("kinds_2_all_pairs", pairs_ok, pair_detail)

	# 三种齐全 → +15%，再叠额外无关减益不超 +15%
	_clear_target(e)
	e.add_state(XMira.DEBUFF_PDEF)
	e.add_state(XMira.DEBUFF_MDEF)
	e.buffs[XMira.DEBUFF_AGI_PARAM] = -2
	e.buffs[2] = -1
	e.buffs[3] = -1
	e.buffs[5] = -1
	e.add_state(4)
	_check("kinds_3_cap_15", XMira.tq_sovereignty_kinds(e) == 3 and is_equal_approx(_mul_product(XMira.tq_ops(atk1, mira, e), "finalMultiplier"), 1.15),
		[XMira.tq_sovereignty_kinds(e), XMira.tq_ops(atk1, mira, e)])

	# 无关减益与敏捷增益不计数
	_clear_target(e)
	e.buffs[XMira.DEBUFF_AGI_PARAM] = 1
	e.buffs[2] = -2
	e.buffs[3] = -2
	e.buffs[5] = -2
	e.add_state(4)
	_check("other_debuffs_and_agi_buff_ignored", XMira.tq_sovereignty_kinds(e) == 0
		and is_equal_approx(_mul_product(XMira.tq_ops(atk1, mira, e), "finalMultiplier"), 1.0),
		[XMira.tq_sovereignty_kinds(e), XMira.tq_ops(atk1, mira, e)])

	# 4. 真实 XDamage.calculate 端到端比例验证（同目标有/无 10164 对比，剥离 2593/2594 自身降防影响）
	mira.skill_ids.erase(10166)
	var calc_ok := true
	var calc_detail := []
	for step in [[1, true, false, false, 1.05], [2, true, true, false, 1.10], [3, true, true, true, 1.15]]:
		_clear_target(e)
		if step[1]: e.add_state(XMira.DEBUFF_PDEF)
		if step[2]: e.add_state(XMira.DEBUFF_MDEF)
		if step[3]: e.buffs[XMira.DEBUFF_AGI_PARAM] = -1
		mira.skill_ids.erase(10164)
		var d_off := _dmg(sk10148, mira, e)
		mira.skill_ids.append(10164)
		var d_on := _dmg(sk10148, mira, e)
		var ratio := d_on / maxf(1.0, d_off)
		calc_detail.append([step[0], d_off, d_on, ratio, step[4]])
		if d_off <= 0.0 or absf(ratio - float(step[4])) > 0.005:
			calc_ok = false
	_check("real_damage_calc_ratios", calc_ok, calc_detail)

	# 禁忌 10166（+10%）与终焉王权 10164（+15%）叠乘＝1.265
	mira.skill_ids.erase(10164)
	var d_base := _dmg(sk10148, mira, e)
	mira.skill_ids.append(10164)
	mira.skill_ids.append(10166)
	var d_both := _dmg(sk10148, mira, e)
	var ops_both := XMira.tq_ops(sk10148, mira, e)
	_check("stack_with_10166_1265", is_equal_approx(_mul_product(ops_both, "finalMultiplier"), 1.1 * 1.15)
		and absf(d_both / maxf(1.0, d_base) - 1.265) < 0.005,
		{"ops": ops_both, "d_base": d_base, "d_both": d_both, "ratio": d_both / maxf(1.0, d_base)})

	# 5. 形态、前置与物品守卫
	lg._state_remove(mira, XMira.DRAGON)
	var human_ops := XMira.tq_ops(atk1, mira, e)
	_check("human_form_no_bonus", not XMira.dragon(mira) and is_equal_approx(_mul_product(human_ops, "finalMultiplier"), 1.0), human_ops)
	lg._state_add(mira, XMira.DRAGON)
	mira.skill_ids.erase(10164)
	var unlearned_ops := XMira.tq_ops(atk1, mira, e)
	_check("unlearned_10164_no_bonus", is_equal_approx(_mul_product(unlearned_ops, "finalMultiplier"), 1.0), unlearned_ops)
	mira.skill_ids.append(10164)
	var item_ops := XMira.tq_ops({"id": 1, "itypeId": 1, "consumable": true}, mira, e)
	_check("item_excluded", item_ops.is_empty(), item_ops)

	# 6. 伤害账本同步与守卫零违规
	XTianqiLedger.violations.clear()
	var d_audit := _dmg(sk10148, mira, e)
	var row := XTianqiLedger.row("module.tianqi_modules")
	_check("ledger_synced_and_zero_violations", d_audit > 0.0 and XTianqiLedger.violations.is_empty()
		and str(row.get("status", "")) == "allowed" and (row.get("fields", []) as Array).has("finalMultiplier")
		and str(row.get("note", "")).contains("10164") and str(row.get("note", "")).contains("终焉王权"),
		{"violations": XTianqiLedger.violations, "row": row})

	# 7. cards_on 守卫关闭时不生效
	var p4_was := XTianqiBase.PHASE4
	var c_was := XTianqiSkills.CARDS
	XTianqiBase.PHASE4 = false
	XTianqiSkills.CARDS = false
	var off_ops := XMira.tq_ops(sk10148, mira, e)
	XTianqiBase.PHASE4 = p4_was
	XTianqiSkills.CARDS = c_was
	_check("cards_off_guard", off_ops.is_empty(), off_ops)

	lg.end_battle(0)

	# 8. 西游档零改动
	var xs: XState = _h._make_xiyou([MIRA], 25)
	xs.actor_max_level = 99
	xs.actor_advance[MIRA] = 3
	XState.current = xs
	var xm: XActor = xs.actor(MIRA)
	xm.change_level(70)
	for sk_id in [10148, 10161, 10164]:
		if not xm.skill_ids.has(sk_id):
			xm.learn_skill(sk_id)
	xm.add_state(XMira.DRAGON)
	var xlg := XBattleLogic.new()
	xlg.setup(2, xs)
	var xe: XBattler = xlg.enemies[0]
	xe.add_state(XMira.DEBUFF_PDEF)
	xe.add_state(XMira.DEBUFF_MDEF)
	xe.buffs[XMira.DEBUFF_AGI_PARAM] = -1
	var xrec := XDB.rec("Skills", 10164)
	var xnote := str(xrec.get("note", ""))
	var xnb := XNumberBoost.damage_ops(XDB.rec("Skills", 10148), xm, xe)
	_check("xiyou_zero_change", not XTianqiSkills.cards_on()
		and XMira.tq_ops(XDB.rec("Skills", 10148), xm, xe).is_empty()
		and xnote.contains("黑龙专属攻击伤害×2") and not xnote.contains("物防崩解")
		and is_equal_approx(_mul_product(xnb, "settlementMultiplier"), 2.0),
		{"cards_on": XTianqiSkills.cards_on(), "tq_ops": XMira.tq_ops(XDB.rec("Skills", 10148), xm, xe), "xnb": xnb, "xnote": xnote})
	xlg.end_battle(0)
	XState.current = null
	_h.free()

	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
