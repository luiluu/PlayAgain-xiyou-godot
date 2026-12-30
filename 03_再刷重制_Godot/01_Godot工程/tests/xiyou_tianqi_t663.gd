extends Node
## T663（天启卡面遗留：黄泉 10183 赤雨暴烈收口＋镜流 10194 星魂动态行＋10171-10174 段数分流＋4578/4579 旧行＋2628/2629 状态说明＋10196 血契）：
## 1. 10183 赤雨暴烈按协调定 B 改卡面「效果：原暴击伤害加成已移除」，不动代码数值，保住 T643；
## 2. 10194 星魂动态行（XYomiJingliu.star_rows/help_rows 与 XCharacterHelp._dyn2）天启篇仅列仍生效的 I/IV/V，MODULE_CAP 关时回退；
##    character_help.gd:595-597 黄泉 10171-10174 动态段数按 XTianqiSkills.cards_on() 分流，不再硬编码 6666；
##    gear armor:4578/4579 清掉原版「赤雨连势＋77%」「所有寒冰伤害＋30%；本人主动技能伤害＋25%」残留行；
## 3. 霜痕 2628、月隙 2629 状态说明补「{170}技能对其伤害 +10%」（天启篇展开为眼罩师祖）；
## 4. 血契 10196「一次 +15%」改「共 +15%」；
## 5. 只管天启篇，西游档零改动。

const YOMI := 169
const JINGLIU := 170
var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _help_text(obj: Dictionary, kind := "skill", actor = null) -> String:
	var prev = XHelpCard.scene_actor
	XHelpCard.scene_actor = actor
	var rows := XHelpCard.content(obj, kind)
	XHelpCard.scene_actor = prev
	return "\n".join(rows.map(func(r): return XHelpCard.plain(str(r[0]))))


func _run() -> void:
	XTianqi.JOIN_GIFTS = false
	XMessageBox.auto = true
	XTianqiSkills.reload_table()
	XTianqiLedger.reload_table()

	# ---- 一、天启篇模式 ----
	var s := XTianqi.start_new_game(3, "lianyu", [YOMI, JINGLIU])
	XTianqi.take_pending()
	for id in [YOMI, JINGLIU]:
		if not s.party.has(id):
			XTianqi._joining = true
			s.add_actor(id)
			XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	var yomi: XActor = s.actor(YOMI)
	var jl: XActor = s.actor(JINGLIU)
	yomi.change_level(50)
	jl.change_level(50)
	yomi.learn_skill(10183)
	jl.learn_skill(10194)
	jl.learn_skill(10196)
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var foe: XBattler = lg.enemies[0]

	# 验收 1：10183 赤雨暴烈改卡面收口、不加爆伤数值
	var sk10183 := XDB.rec("Skills", 10183)
	var t10183 := _help_text(sk10183, "skill", yomi)
	var cap_ops: Array = XActorDamageHooks.capture(XDB.rec("Skills", 10171), yomi, foe).ops
	var has_crit_add := cap_ops.any(func(o): return str(o.get("field", "")) == "criticalAdd" and float(o.get("value", 0.0)) > 0.0)
	_check("tq_10183_card_and_no_crit_add",
		XTianqiSkills.cards_on() and t10183.contains("效果：原暴击伤害加成已移除")
		and not t10183.contains("+50%") and not t10183.contains("666%") and not has_crit_add,
		{"text": t10183, "has_crit_add": has_crit_add})

	# 验收 2a：10194 星魂动态行（help_rows + _dyn2 + 完整渲染）
	var sk10194 := XDB.rec("Skills", 10194)
	var base10194 := [["名字", 20, "#fff", false, 0]]
	var hr_tq := XYomiJingliu.help_rows(sk10194, base10194)
	var hr_tq_txt := "\n".join(hr_tq.map(func(r): return str(r[0])))
	var t10194 := _help_text(sk10194, "skill", jl)
	var dyn10194 := str(XCharacterHelp._dyn2(sk10194, jl).get("成长：已解锁星魂", ""))
	_check("tq_10194_star_rows_only_active",
		XYomiJingliu.star_rows().size() == 3 and hr_tq.size() == 4
		and hr_tq_txt.contains("星魂 I") and hr_tq_txt.contains("星魂 IV") and hr_tq_txt.contains("星魂 V")
		and not hr_tq_txt.contains("星魂 II") and not hr_tq_txt.contains("星魂 III") and not hr_tq_txt.contains("星魂 VI"),
		hr_tq_txt)
	_check("tq_10194_dyn2_and_card_clean",
		dyn10194 == "成长：已解锁星魂：最大生命＋100%；物攻＋100%；额外最大生命＋100%"
		and t10194.contains("星魂 I") and t10194.contains("星魂 IV") and t10194.contains("星魂 V")
		and not t10194.contains("寒冰伤害") and not t10194.contains("普通战技伤害") and not t10194.contains("强化战技伤害"),
		{"dyn": dyn10194, "card": t10194})

	# MODULE_CAP 回退开关验证
	XTianqiSkills.MODULE_CAP = false
	var cap_off_size := XYomiJingliu.star_rows().size()
	XTianqiSkills.MODULE_CAP = true
	_check("tq_10194_module_cap_revert", cap_off_size == 6 and XYomiJingliu.star_rows().size() == 3, cap_off_size)

	# 验收 2b：character_help.gd:595-597 黄泉 10171-10174 动态段数行天启篇分流
	var yomi_dyn_ok := true
	var yomi_dyn_bad := []
	for sid in [10171, 10172, 10173, 10174]:
		var sk := XDB.rec("Skills", sid)
		var seg_line := str(XCharacterHelp._dyn2(sk, yomi).get("段数：", ""))
		var card_txt := _help_text(sk, "skill", yomi)
		if not seg_line.contains("幸运达物攻一半 +1 段、等于物攻 +2 段，额外段半伤") or seg_line.contains("6666") or card_txt.contains("6666"):
			yomi_dyn_ok = false
			yomi_dyn_bad.append([sid, seg_line])
	_check("tq_yomi_dyn_segments_no_6666", yomi_dyn_ok, yomi_dyn_bad)

	# 验收 2c：gear armor:4578/4579 清旧行
	var a4578_tq: Dictionary = XTianqiSkills.gear_view(XGear.template("armor", 4578))
	var t4578 := _help_text(a4578_tq, "armor", yomi)
	var a4579_tq: Dictionary = XTianqiSkills.gear_view(XGear.template("armor", 4579))
	var t4579 := _help_text(a4579_tq, "armor", jl)
	_check("tq_armor_4578_clean",
		t4578.contains("命中带集真赤的目标时伤害 +20%")
		and not t4578.contains("赤雨连势") and not t4578.contains("77%"),
		t4578)
	_check("tq_armor_4579_clean",
		t4579.contains("队友被眼罩师祖扣除的生命，回合末返还 50%")
		and not t4579.contains("所有寒冰伤害") and not t4579.contains("本人主动技能伤害"),
		t4579)

	# 验收 3：霜痕 2628、月隙 2629 补「{170}技能对其伤害 +10%」
	var st2628 := XPartyStatusPanel.description(XDB.rec("States", 2628))
	var st2629 := XPartyStatusPanel.description(XDB.rec("States", 2629))
	_check("tq_state_2628_frost",
		st2628.contains("眼罩师祖技能对其伤害 +10%") and st2628.contains("下次「霜痕尽裂」伤害 +20% 并移除")
		and not st2628.contains("{170}") and not st2628.contains("镜流") and not st2628.contains("引爆"),
		st2628)
	_check("tq_state_2629_gap",
		st2629.contains("眼罩师祖技能对其伤害 +10%") and st2629.contains("进阶后物抗 −10%")
		and st2629.contains("碎月穿霜或寒川映月后移除")
		and not st2629.contains("{170}") and not st2629.contains("镜流") and not st2629.contains("寒冰抗性"),
		st2629)

	# 验收 4：血契 10196「一次 +15%」改「共 +15%」
	var t10196 := _help_text(XDB.rec("Skills", 10196), "skill", jl)
	_check("tq_10196_blood_pact_wording",
		t10196.contains("眼罩师祖剑技伤害共 +15%（每本剑意各 +5%，不随后续进阶叠加）")
		and not t10196.contains("一次 +15%"),
		t10196)

	# ---- 二、西游档零改动 ----
	lg.end_battle(0)
	var xs := XState.new_game_blank()
	xs.map_id = 4
	XState.current = xs
	var xy_yomi: XActor = xs.actor(YOMI)
	var xy_jl: XActor = xs.actor(JINGLIU)
	xy_yomi.change_level(50)
	xy_jl.change_level(50)
	xy_yomi.learn_skill(10183)
	xy_jl.learn_skill(10194)
	xy_jl.learn_skill(10196)
	var xlg := XBattleLogic.new()
	xlg.setup(2, xs)
	var xfoe: XBattler = xlg.enemies[0]

	var xy_t10183 := _help_text(XDB.rec("Skills", 10183), "skill", xy_yomi)
	var xy_ops := XYomiJingliu.damage_ops(XDB.rec("Skills", 10171), xy_yomi, xfoe)
	var xy_crit_666 := xy_ops.any(func(o): return str(o.get("field", "")) == "criticalAdd" and is_equal_approx(float(o.get("value", 0.0)), 6.66))
	_check("xy_10183_unchanged", not XTianqiSkills.cards_on() and xy_t10183.contains("暴击伤害＋666%") and xy_crit_666, xy_t10183)

	var xy_hr := XYomiJingliu.help_rows(XDB.rec("Skills", 10194), base10194)
	var xy_dyn10194 := str(XCharacterHelp._dyn2(XDB.rec("Skills", 10194), xy_jl).get("成长：已解锁星魂", ""))
	_check("xy_10194_unchanged",
		XYomiJingliu.star_rows().size() == 6 and xy_hr.size() == 7
		and xy_dyn10194.contains("寒冰伤害＋100%") and xy_dyn10194.contains("强化战技伤害＋100%"),
		{"size": xy_hr.size(), "dyn": xy_dyn10194})

	var xy_seg := str(XCharacterHelp._dyn2(XDB.rec("Skills", 10171), xy_yomi).get("段数：", ""))
	_check("xy_yomi_dyn_segments_unchanged", xy_seg.contains("幸运每6666点＋1段，最多＋6"), xy_seg)

	var xy_t4578 := _help_text(XTianqiSkills.gear_view(XGear.template("armor", 4578)), "armor", xy_yomi)
	var xy_t4579 := _help_text(XTianqiSkills.gear_view(XGear.template("armor", 4579)), "armor", xy_jl)
	_check("xy_armors_unchanged",
		xy_t4578.contains("赤雨连势") and xy_t4578.contains("77%")
		and xy_t4579.contains("所有寒冰伤害＋30%") and xy_t4579.contains("本人主动技能伤害＋25%"),
		{"4578": xy_t4578, "4579": xy_t4579})

	var xy_2628 := XPartyStatusPanel.description(XDB.rec("States", 2628))
	var xy_2629 := XPartyStatusPanel.description(XDB.rec("States", 2629))
	var xy_10196 := _help_text(XDB.rec("Skills", 10196), "skill", xy_jl)
	_check("xy_states_and_10196_unchanged",
		xy_2628.contains("下次霜痕尽裂引爆一次") and xy_2629.contains("降低物防和寒冰抗性")
		and xy_10196.contains("寒川映月上限") and not xy_10196.contains("共 +15%"),
		{"2628": xy_2628, "2629": xy_2629, "10196": xy_10196})

	xlg.end_battle(0)
	XState.current = null

	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_t663", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
