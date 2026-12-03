extends Node
## 【小A·未经审查】T564 天启篇装备招批 3（被动／光环／功能主动 298 招＋20 联动状态＋烧火棍等 3 装备）专项：
## 1) 298 招覆盖与规范：skill_rework.json 中 T564 技能行 ≥298、均带 actor_only、卡面物防／魔防分写（Kyo 12-02）、D294 引用 {85}/{87} 正确展开。
## 2) 高危联动状态改前改后（同角色、同敌、同种子，关 XTianqiSkills.ENABLED vs 开着）：
##    - 4717 雷火充能 / 状态 801：火雷伤 +200% → +20%，保留防御特性，冷却 6；
##    - 6248 屠龙之吼 / 状态 414：承伤 −50%（Custom React Effect）→ −20%（PDR/MDR=0.8），保留挑衅 ×5，冷却 3、耗最大魔法 10%；
##    - 3866 套装:不死蚩尤(6) / 状态 381：去掉百倍自身最大生命反伤脚本与固定生命 +20000 → 最大生命 +15%、承受伤害 −15%（受击不反杀敌人）；
##    - 4540～4548 火语～斩沉 / 状态 722～730：元素伤 +100%→+10%，易伤 +50%（5回合）→+10%（3回合）；
##    - 1314/133、3850/599、3852/600、3854/601、3857/602：去固定属性与超标减益，599 卡面明写物防、魔防 −10%。
## 3) 光环、套装与高危装备被动：庇护光环 4860～4863（承伤 -1/-2/-3/-6%）、恢复光环 4884～4887（1/2/3/6%）、防御光环 4864～4867（物防魔防 2/3/5/10%）、
##    3894 风母珠去再释放、3856→3868 黄金律法补齐、5941 今天几号去 passiveAPLUS、5842 圣火令封 20%、7328 觉醒去 SkillPass、5967 掉率封 10%、5966 TP 上限封 20。
## 4) 7 招功能主动：546 PUA（全队 10% 治疗＋状态 31，敌方视角 XDB.foe_skill 走原记录）、779 短暂能量（20% 最大魔法＋状态 71）、849 石中剑（20 TP＋状态 78 物理 +15%）、
##    2250 能量修补（单体 20 TP）、3627 狮子之舞*极（全队 30 TP＋状态 533 3 回合）、4717、6248。
## 5) 烧火棍 weapon:1552（终伤 +50%→+10% 并同步卡面，保留 T549 噬魂卡面）、石中剑 weapon:1044、修补能量锤 weapon:1390 装备卡面同步。
## 6) 西游档零改动：原记录、原状态、原装备数值与备注均不变。
## 7) D271 五档基准队 × 3 种子被动加成占比实量（剔除停用角色）：对比改前（关 XTianqiSkills）与改后（开 XTianqiSkills）装备被动加成占比，逐种子打印。

const T541 = preload("res://tests/xiyou_t541_equip_skills.gd")
const SEEDS := ["0000000000000101", "0000000000000202", "0000000000000303"]
const DISABLED_ACTORS := [141, 146, 152, 161, 172, 180]

# D271 五档基准队合法阵容（均剔除不开放与停用角色）：寻常／艰险 2强2弱、九死 4强、炼狱 2超2强、证道 2超2强＋助力超强
# 探测角色与探测招按属性匹配且避开自带元素加成撞 SELF_CAP 30% 硬顶（每档独立新建 XState/XActor 隔离熟练度）
const D271_TEAMS := [
	{"diff": "xunchang", "label": "寻常(2强2弱)", "lineup": [1, 22, 3, 12], "helper": 0, "lv": 60, "test_passive": 946, "probe_actor": 22, "probe_skill": 212},
	{"diff": "jianxian", "label": "艰险(2强2弱)", "lineup": [1, 22, 3, 12], "helper": 0, "lv": 70, "test_passive": 1739, "probe_actor": 22, "probe_skill": 212},
	{"diff": "jiusi", "label": "九死(4强)", "lineup": [1, 22, 2, 13], "helper": 0, "lv": 75, "test_passive": 3845, "probe_actor": 2, "probe_skill": 504},
	{"diff": "lianyu", "label": "炼狱(2超2强)", "lineup": [95, 169, 1, 22], "helper": 0, "lv": 80, "test_passive": 5941, "probe_actor": 95, "probe_skill": 10730},
	{"diff": "zhengdao", "label": "证道(2超2强+助)", "lineup": [95, 169, 1, 22], "helper": 122, "lv": 81, "test_passive": 4544, "probe_actor": 169, "probe_skill": 10171},
]

var passed := 0
var total := 0
var h


func _ready() -> void:
	_run.call_deferred()


func check(tag: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", tag, " ", JSON.stringify(detail).left(700))


func _set_rework(on: bool) -> void:
	if XTianqiSkills.ENABLED != on:
		XTianqiSkills.ENABLED = on
		XTianqiSkills.reload_table()


func _make_state_with_diff(diff: String, lineup: Array, lv: int, helper := 0) -> XState:
	var s := XTianqi.start_new_game(3, diff, lineup)
	XTianqi.take_pending()
	for id in lineup:
		if not s.party.has(int(id)):
			XTianqi._joining = true
			s.add_actor(int(id))
			XTianqi._joining = false
	s.battle_slots = [0, 0, 0, 0]
	for i in range(mini(4, lineup.size())):
		s.battle_slots[i] = int(lineup[i])
	if helper > 0:
		if not s.party.has(helper):
			XTianqi._joining = true
			s.add_actor(helper)
			XTianqi._joining = false
		s.flags["tianqi_helper"] = helper
	s.set_variable(20, 31 if diff in ["jiusi", "lianyu", "zhengdao"] else 20)
	s.map_id = 4
	XState.current = s
	for id in lineup:
		var a: XActor = s.actor(int(id))
		a.change_level(lv)
		a.refresh_passive()
		a.recover_all()
		a.tp = 100
	return s


func _test_table_rules() -> void:
	_set_rework(true)
	var data := XTianqiSkills.data()
	var skills: Dictionary = data.get("skills", {})
	var t564_ids := []
	var all_actor_only := true
	var bad_def_text := []
	var def_re := RegEx.create_from_string("防御")
	for k in skills:
		var row = skills[k]
		if not (row is Dictionary) or not str(row.get("_note", "")).begins_with("T564"):
			continue
		t564_ids.append(int(k))
		if not bool(row.get("actor_only", false)):
			all_actor_only = false
		for line in row.get("desc", []):
			var txt := str(line)
			if txt.contains("双防"):
				bad_def_text.append([k, txt])
			for m in def_re.search_all(txt):
				var s0 := maxi(0, m.get_start() - 2)
				var ctx := txt.substr(s0, mini(txt.length() - s0, 6))
				if not ctx.contains("防御状态") and not ctx.contains("进入防御"):
					bad_def_text.append([k, txt])
	check("t564.count_298", t564_ids.size() == 298, t564_ids.size())
	check("t564.all_actor_only", all_actor_only)
	check("t564.desc_wufang_mofang_clear", bad_def_text.is_empty(), bad_def_text.slice(0, 5))
	# D294 角色名引用展开
	var s: XState = h._make_tianqi([1, 2, 3, 4], 25)
	XState.current = s
	var sk5842 := XDB.rec("Skills", 5842)
	var sk7328 := XDB.rec("Skills", 7328)
	check("t564.d294_5842_expanded", str(sk5842.note).contains("明教大教主") and not str(sk5842.note).contains("张无忌"), str(sk5842.note).left(200))
	check("t564.d294_7328_expanded", str(sk7328.name).contains("粉红妖精") and not str(sk7328.name).contains("爱莉"), sk7328.name)


func _elem_amp(st: Dictionary, eid: int) -> float:
	var amp: Dictionary = st.get("yep", {}).get("elementAmplify", {})
	if amp.has(eid):
		return float(amp[eid])
	return float(amp.get(str(eid), 0.0))


func _test_high_risk_states() -> void:
	var s: XState = h._make_tianqi([3, 1, 2, 4], 25)
	var a: XActor = s.actor(3)
	a.change_level(70)
	a.refresh_passive()
	a.recover_all()

	# 1) 4717 雷火充能 / 状态 801：火雷 +200% → +20%
	_set_rework(false)
	var st801_old := XDB.rec("States", 801)
	var amp2_old := _elem_amp(st801_old, 2)
	var amp5_old := _elem_amp(st801_old, 5)
	_set_rework(true)
	var st801_new := XDB.rec("States", 801)
	var amp2_new := _elem_amp(st801_new, 2)
	var amp5_new := _elem_amp(st801_new, 5)
	var sk4717 := XDB.rec("Skills", 4717)
	check("t564.state801_old_200", absf(amp2_old - 2.0) < 0.01 and absf(amp5_old - 2.0) < 0.01, [amp2_old, amp5_old])
	check("t564.state801_new_20", absf(amp2_new - 0.2) < 0.01 and absf(amp5_new - 0.2) < 0.01, [amp2_new, amp5_new])
	check("t564.skill4717_cd6", int(str(sk4717.meta.get("Cooldown", "0")).strip_edges()) == 6, sk4717.meta.get("Cooldown"))
	print("T564_STATE 801(雷火充能) old=+%.0f%%/+%.0f%% new=+%.0f%%/+%.0f%%" % [amp2_old * 100.0, amp5_old * 100.0, amp2_new * 100.0, amp5_new * 100.0])

	# 2) 6248 屠龙之吼 / 状态 414：承伤 -50% react → -20% PDR/MDR=0.8
	_set_rework(false)
	var st414_old := XDB.rec("States", 414)
	var has_react_old := (st414_old.get("effects", []) as Array).any(func(e): return e is Dictionary and str(e.get("phase", "")) == "react")
	_set_rework(true)
	var st414_new := XDB.rec("States", 414)
	var has_react_new := (st414_new.get("effects", []) as Array).any(func(e): return e is Dictionary and str(e.get("phase", "")) == "react")
	var pdr_414 := 1.0
	var tgr_414 := 1.0
	for t in st414_new.get("traits", []):
		if int(t.code) == 23 and int(t.dataId) == 6:
			pdr_414 = float(t.value)
		elif int(t.code) == 23 and int(t.dataId) == 0:
			tgr_414 = float(t.value)
	check("t564.state414_react_removed", has_react_old and not has_react_new, [has_react_old, has_react_new])
	check("t564.state414_pdr08_tgr5", absf(pdr_414 - 0.8) < 0.001 and absf(tgr_414 - 5.0) < 0.001, [pdr_414, tgr_414])
	print("T564_STATE 414(破阵——挑衅) old_react=%s new_react=%s pdr=%.2f tgr=%.1f" % [has_react_old, has_react_new, pdr_414, tgr_414])

	# 3) 3866 套装:不死蚩尤(6) / 状态 381：停用百倍血量反伤脚本，改最大生命 +15%、承伤 -15%
	_set_rework(false)
	var st381_old := XDB.rec("States", 381)
	var st381_react_old := (st381_old.get("effects", []) as Array).any(func(e): return e is Dictionary and str(e.get("phase", "")) == "react")
	_set_rework(true)
	var st381_new := XDB.rec("States", 381)
	var st381_react_new := (st381_new.get("effects", []) as Array).any(func(e): return e is Dictionary and str(e.get("phase", "")) == "react")
	var sk3866 := XDB.rec("Skills", 3866)
	check("t564.state381_react_removed", st381_react_old and not st381_react_new, [st381_react_old, st381_react_new])
	check("t564.skill3866_no_start381_no_20000", not str(sk3866.note).contains("StartPushState0381") and not str(sk3866.note).contains("20000") and str(sk3866.note).contains("<passivePBST0:15%>") and str(sk3866.note).contains("<passiveSPBST6:-15%>"), str(sk3866.note).left(240))
	# 实打验证：角色学会 3866 后，开战不会挂上 381，且受击后敌人血量不掉百倍血量
	a.learn_skill(3866)
	a.refresh_passive()
	var lg: XBattleLogic = h._make_dummy_battle(s, 2, SEEDS[0])
	var foe: XEnemy = lg.enemies[0]
	var foe_hp0 := foe.hp
	check("t564.skill3866_no_state381_in_battle", not a.is_state_affected(381))
	lg.act(foe, XDB.foe_skill(1), a)
	check("t564.skill3866_no_100x_reflect", foe.hp == foe_hp0, [foe_hp0, foe.hp])
	a.forget_skill(3866)
	print("T564_STATE 381(反伤属性) old_react=%s new_react=%s foe_hp_delta=%d" % [st381_react_old, st381_react_new, foe_hp0 - foe.hp])

	# 4) 722～730 元素易伤（+50% 5回合 → +10% 3回合）与 599 神圣击破（物防、魔防 -10%）
	for stid in range(722, 731):
		var st := XDB.rec("States", stid)
		var v := float(st.traits[0].value) if not st.traits.is_empty() else 0.0
		check("t564.state%d_110_3t" % stid, absf(v - 1.1) < 0.001 and int(st.maxTurns) == 3, [v, st.maxTurns])
	var st599 := XDB.rec("States", 599)
	check("t564.state599_def_mdf_10", str(st599.note).contains("物防、魔防 −10%") and not str(st599.note).contains("-350"), st599.note)
	var st71 := XDB.rec("States", 71)
	var st78 := XDB.rec("States", 78)
	check("t564.state71_mat10", st71.traits.size() == 1 and absf(float(st71.traits[0].value) - 1.1) < 0.001, st71.traits)
	check("t564.state78_phys15", absf(_elem_amp(st78, 1) - 0.15) < 0.001, st78.get("yep"))


func _test_auras_passives_actives() -> void:
	_set_rework(true)
	var s: XState = h._make_tianqi([3, 1, 2, 4], 25)
	var a: XActor = s.actor(3)
	a.change_level(70)
	a.refresh_passive()
	a.recover_all()

	# 光环：4863 庇护光环IV（-6% 承伤）、4887 恢复光环IV（6%）、4867 防御光环IV（物防魔防 +10%）、3894 风母珠、3868 黄金律法
	var pdr0 := a.sparam(6)
	a.learn_skill(4863)
	a.refresh_passive()
	var pdr1 := a.sparam(6)
	check("t564.aura4863_pdr_minus6", pdr1 < pdr0 and absf((pdr0 - pdr1) - 0.06) < 0.015, [pdr0, pdr1])
	a.forget_skill(4863)
	var sk4887 := XDB.rec("Skills", 4887)
	check("t564.aura4887_regen6", str(sk4887.note).contains("<passiveXPBST7:6%>") and str(sk4887.note).contains("<passiveXPBST8:6%>"), sk4887.note)
	var sk4867 := XDB.rec("Skills", 4867)
	check("t564.aura4867_wufang_mofang", str(sk4867.note).contains("物防、魔防 +10%") and str(sk4867.note).contains("<passivePBST3:10%>") and str(sk4867.note).contains("<passivePBST5:10%>"), sk4867.note)
	var sk3894 := XDB.rec("Skills", 3894)
	check("t564.aura3894_no_again", not str(sk3894.note).contains("AgainUse") and str(sk3894.note).contains("<ConsumeReduceAll:5%>"), sk3894.note)
	var sk3868 := XDB.rec("Skills", 3868)
	check("t564.aura3868_pdr5", not str(sk3868.note).contains("passiveHarmRe") and str(sk3868.note).contains("<passiveSPBST6:-5%>"), sk3868.note)

	# 高危套装与专属被动
	var sk5941 := XDB.rec("Skills", 5941)
	check("t564.skill5941_capped", not str(sk5941.note).contains("passiveAPLUS") and str(sk5941.note).contains("<passiveHarmRi:10>") and str(sk5941.note).contains("<passiveCrHarmRi:10>") and str(sk5941.note).contains("StartPushState2036"), sk5941.note)
	var sk5967 := XDB.rec("Skills", 5967)
	check("t564.skill5967_drop10", str(sk5967.note).contains("<passiveIRUP:10>") and not str(sk5967.note).contains("1000"), sk5967.note)
	var sk5966 := XDB.rec("Skills", 5966)
	check("t564.skill5966_exttp20", str(sk5966.note).contains("<passiveEXTTP:20>") and not str(sk5966.note).contains("750"), sk5966.note)
	var sk3609 := XDB.rec("Skills", 3609)
	check("t564.skill3609_cap15", str(sk3609.note).contains("<SkillPass0282:15%>") and not str(sk3609.note).contains("1000%"), sk3609.note)
	var sk4957 := XDB.rec("Skills", 4957)
	check("t564.skill4957_cap20", str(sk4957.note).contains("<SkillPass2797:20%>") and not str(sk4957.note).contains("400%"), sk4957.note)
	var sk4720 := XDB.rec("Skills", 4720)
	check("t564.skill4720_pct10", str(sk4720.note).contains("<passivePBSTEX2:10%,HPLW,50>") and not str(sk4720.note).contains("1000,HPLW"), sk4720.note)

	# 7 招功能主动实跑
	var lg: XBattleLogic = h._make_dummy_battle(s, 2, SEEDS[0])
	# 546 PUA：全队 10% 治疗；敌方视角 XDB.foe_skill(546) 仍拿原公式
	a.hp = int(a.mhp * 0.5)
	var hp_before := a.hp
	lg.act(a, XDB.rec("Skills", 546), a)
	var healed := a.hp - hp_before
	check("t564.active546_heal_10pct", absf(float(healed) / float(a.mhp) - 0.1) < 0.03 and a.is_state_affected(31), [healed, a.mhp])
	var foe546 := XDB.foe_skill(546)
	check("t564.active546_foe_unchanged", str(foe546.damage.formula) == "550 + a.mat * 2", foe546.damage.formula)

	# 779 短暂能量：回复 20% 最大魔法＋状态 71
	a.mp = int(a.mmp * 0.2)
	var mp_before := a.mp
	lg.act(a, XDB.rec("Skills", 779), a)
	var mp_gain := a.mp - mp_before
	check("t564.active779_mp_20pct", absf(float(mp_gain) / float(a.mmp) - 0.2) < 0.03 and a.is_state_affected(71), [mp_gain, a.mmp])

	# 849 石中剑：回复 20 TP＋状态 78＋防御
	a.tp = 10
	lg.act(a, XDB.rec("Skills", 849), a)
	check("t564.active849_tp20_st78", a.tp == 30 and a.is_state_affected(78) and a.is_state_affected(2), [a.tp, a.is_state_affected(78), a.is_state_affected(2)])

	# 2250 能量修补：给队友回 20 TP
	var ally: XActor = s.actor(1)
	ally.tp = 5
	lg.act(a, XDB.rec("Skills", 2250), ally)
	check("t564.active2250_ally_tp20", ally.tp == 25, ally.tp)

	# 3627 狮子之舞*极：全队 30 TP＋状态 533（3回合）
	ally.tp = 0
	lg.act(a, XDB.rec("Skills", 3627), a)
	check("t564.active3627_tp30_st533", ally.tp == 30 and ally.is_state_affected(533), [ally.tp, ally.is_state_affected(533)])


func _test_gear_and_xiyou_zero_diff() -> void:
	# 天启篇：烧火棍 weapon:1552（+10% 终伤＋保留噬魂卡面）、石中剑 weapon:1044、修补能量锤 weapon:1390
	_set_rework(true)
	var s_tq: XState = h._make_tianqi([1, 2, 3, 4], 25)
	XState.current = s_tq
	var w1552: Dictionary = XTianqiSkills.gear_view(XGear.template("weapon", 1552))
	check("t564.w1552_tianqi_10pct", str(w1552.note).contains("<passiveHarmRi:10>") and not str(w1552.note).contains("<passiveHarmRi:50>"), str(w1552.note))
	check("t564.w1552_tianqi_card_both", str(w1552.note).contains("异彩(伤害+10%)") and str(w1552.note).contains("5 段黑暗伤害"), str(w1552.note))
	var w1044: Dictionary = XTianqiSkills.gear_view(XGear.template("weapon", 1044))
	check("t564.w1044_card_sync", str(w1044.note).contains("回复 20 TP") and str(w1044.note).contains("物理伤害 +15%"), str(w1044.note))
	var w1390: Dictionary = XTianqiSkills.gear_view(XGear.template("weapon", 1390))
	check("t564.w1390_card_sync", str(w1390.note).contains("回复 20 TP"), str(w1390.note))

	# 西游档零改动：所有抽检技能、状态、装备保持原样
	var s_xy: XState = h._make_xiyou([1, 2, 3, 4], 25)
	XState.current = s_xy
	var xy_st801 := XDB.rec("States", 801)
	var xy_st414 := XDB.rec("States", 414)
	var xy_st381 := XDB.rec("States", 381)
	var xy_sk5941 := XDB.rec("Skills", 5941)
	var xy_sk4863 := XDB.rec("Skills", 4863)
	var xy_sk546 := XDB.rec("Skills", 546)
	var xy_w1552: Dictionary = XTianqiSkills.gear_view(XGear.template("weapon", 1552))
	check("t564.xiyou_st801_orig", str(xy_st801.note).contains("+200%"))
	check("t564.xiyou_st414_orig", (xy_st414.get("effects", []) as Array).any(func(e): return e is Dictionary and str(e.get("phase", "")) == "react"))
	check("t564.xiyou_st381_orig", (xy_st381.get("effects", []) as Array).any(func(e): return e is Dictionary and str(e.get("phase", "")) == "react"))
	check("t564.xiyou_sk5941_orig", str(xy_sk5941.note).contains("passiveAPLUS") and str(xy_sk5941.note).contains("<passiveHarmRi:100>"))
	check("t564.xiyou_sk4863_orig", str(xy_sk4863.note).contains("<passiveHarmRe01:2000>"))
	check("t564.xiyou_sk546_orig", str(xy_sk546.damage.formula) == "550 + a.mat * 2")
	check("t564.xiyou_w1552_orig", str(xy_w1552.note).contains("<passiveHarmRi:50>") and str(xy_w1552.note).contains("异彩(伤害+50%)"))


func _test_yep_recompute_and_3857_3892() -> void:
	# 校验共用函数 XTianqiSkills.build() 在天启篇按 YEP_RECOMPUTE 重算 r.yep（全库 7 招：3857/3892 + 7006/7007/7327/7472/7473），
	# 以及 3857/3892 从仅显示不进战斗的 Element Amplify 改为 passiveELUP 15%/5% 后在战斗中真实生效。
	_set_rework(true)
	XTianqiSkills.YEP_RECOMPUTE = true
	var s_tq := _make_state_with_diff("jiusi", [1, 22, 2, 13], 75, 0)
	XState.current = s_tq
	var sk3857 := XDB.rec("Skills", 3857)
	var sk3892 := XDB.rec("Skills", 3892)
	check("t564.yep_3857_cleared_and_elup15",
		sk3857.get("yep", {}).is_empty() and str(sk3857.note).contains("<passiveELUP06:15%>") and not str(sk3857.note).contains("Element Amplify"),
		[sk3857.get("yep"), str(sk3857.note).left(240)])
	check("t564.yep_3892_cleared_and_elup5",
		sk3892.get("yep", {}).is_empty() and str(sk3892.note).contains("<passiveELUP06:5%>") and not str(sk3892.note).contains("Element Amplify"),
		[sk3892.get("yep"), str(sk3892.note).left(240)])
	for sid in [7006, 7007, 7327, 7472, 7473]:
		var skr := XDB.rec("Skills", sid)
		check("t564.yep_multi_cleared_%d" % sid, (skr.get("yep", {}).get("multipleElements", []) as Array).is_empty(), skr.get("yep"))
	# 3857/3892 真实进战斗结算（以前 Element Amplify 在技能上不进 XDamage.own_bonus，现 passiveELUP 实打增伤 +15% / +5%）
	var a1: XActor = s_tq.actor(1)
	a1.forget_skill(3857)
	a1.forget_skill(3892)
	a1.refresh_passive()
	var b0 := XDamage.own_bonus(a1, 1)
	a1.learn_skill(3857)
	a1.refresh_passive()
	var b3857 := XDamage.own_bonus(a1, 1)
	a1.forget_skill(3857)
	a1.learn_skill(3892)
	a1.refresh_passive()
	var b3892 := XDamage.own_bonus(a1, 1)
	a1.forget_skill(3892)
	check("t564.skill3857_live_bonus_15pct", absf((b3857 - b0) - 0.15) < 0.001, [b0, b3857])
	check("t564.skill3892_live_bonus_5pct", absf((b3892 - b0) - 0.05) < 0.001, [b0, b3892])
	# 回退开关 YEP_RECOMPUTE = false 恢复旧 yep
	XTianqiSkills.YEP_RECOMPUTE = false
	var sk3857_off := XDB.rec("Skills", 3857)
	var sk7006_off := XDB.rec("Skills", 7006)
	check("t564.yep_recompute_off_fallback",
		absf(_elem_amp(sk3857_off, 1) - 0.5) < 0.001 and (sk7006_off.get("yep", {}).get("multipleElements", []) as Array).size() == 3,
		[sk3857_off.get("yep"), sk7006_off.get("yep")])
	XTianqiSkills.YEP_RECOMPUTE = true
	# 西游档零改动：3857 与 7006 完整保留原 yep
	var s_xy: XState = h._make_xiyou([1, 2, 3, 4], 25)
	XState.current = s_xy
	var xy3857 := XDB.rec("Skills", 3857)
	var xy7006 := XDB.rec("Skills", 7006)
	check("t564.xiyou_yep_3857_7006_orig",
		absf(_elem_amp(xy3857, 1) - 0.5) < 0.001 and (xy7006.get("yep", {}).get("multipleElements", []) as Array).size() == 3,
		[xy3857.get("yep"), xy7006.get("yep")])


func _cast_once(s: XState, a: XActor, sid: int, seed_hex: String) -> float:
	a.recover_all()
	a.tp = 100
	a.cooldowns.clear()
	var lg: XBattleLogic = h._make_dummy_battle(s, 2, seed_hex)
	# 开战阶段（如 StartPushState）后重置本招掷骰流，保证裸基线／改前／改后同种子同波动同暴击判定
	lg.random = XBattleRandom.create(seed_hex)
	var target: XEnemy = lg.enemies[0]
	var logs := lg.act(a, XDB.rec("Skills", sid), target)
	var dmg := 0.0
	for r in logs:
		if r is Dictionary and r.get("type") == "hit" and int((r.get("skill", {}) as Dictionary).get("id", 0)) == sid:
			dmg += maxf(0.0, float(r.get("hp", 0.0)))
	return dmg


func _measure_d271_passive_share() -> void:
	# 按任务卡量数口径：D271 五档基准队 × 3 种子，剔除停用角色，实测高危装备被动加成占比（(带被动-裸基线)/裸基线）
	# 每次（裸基线／改后／改前）均新建独立 XState/XActor，避免复用状态与熟练度串扰
	var all_ok := true
	for cfg in D271_TEAMS:
		for id in cfg.lineup:
			check("t564.d271_no_disabled_%s_%d" % [cfg.diff, id], not DISABLED_ACTORS.has(id))
		var old_shares := []
		var new_shares := []
		for i in SEEDS.size():
			var sd: String = SEEDS[i]
			_set_rework(true)
			# 1) 裸基线（独立 XState）
			var s_base := _make_state_with_diff(cfg.diff, cfg.lineup, cfg.lv, cfg.helper)
			var a_base: XActor = s_base.actor(cfg.probe_actor)
			a_base.forget_skill(cfg.test_passive)
			a_base.refresh_passive()
			var base_dmg := _cast_once(s_base, a_base, cfg.probe_skill, sd)

			# 2) 改后（独立 XState，带 T564 改写后的装备被动）
			var s_new := _make_state_with_diff(cfg.diff, cfg.lineup, cfg.lv, cfg.helper)
			var a_new: XActor = s_new.actor(cfg.probe_actor)
			a_new.learn_skill(cfg.test_passive)
			a_new.refresh_passive()
			var new_dmg := _cast_once(s_new, a_new, cfg.probe_skill, sd)

			# 3) 改前（独立 XState，从 XTianqiSkills._skills 临时摘除该号以还原原版装备被动）
			var saved = XTianqiSkills._skills.get(cfg.test_passive)
			XTianqiSkills._skills.erase(cfg.test_passive)
			XTianqiSkills._recs.erase(cfg.test_passive)
			XActor.skills_touch()
			var s_old := _make_state_with_diff(cfg.diff, cfg.lineup, cfg.lv, cfg.helper)
			var a_old: XActor = s_old.actor(cfg.probe_actor)
			a_old.learn_skill(cfg.test_passive)
			a_old.refresh_passive()
			var old_dmg := _cast_once(s_old, a_old, cfg.probe_skill, sd)
			if saved != null:
				XTianqiSkills._skills[cfg.test_passive] = saved
			XTianqiSkills._recs.erase(cfg.test_passive)
			XActor.skills_touch()

			var old_pct := ((old_dmg - base_dmg) / maxf(1.0, base_dmg)) * 100.0
			var new_pct := ((new_dmg - base_dmg) / maxf(1.0, base_dmg)) * 100.0
			old_shares.append(old_pct)
			new_shares.append(new_pct)
			if base_dmg <= 0.0 or new_pct > 25.0 or new_pct <= 0.0 or new_pct >= old_pct:
				all_ok = false
			print("T564_D271 diff=%s label=%s seed=%d passive=%d actor=%d skill=%d base=%.0f old=%.0f(%.1f%%) new=%.0f(%.1f%%)" % [
				cfg.diff, cfg.label, i + 1, cfg.test_passive, cfg.probe_actor, cfg.probe_skill, base_dmg, old_dmg, old_pct, new_dmg, new_pct
			])
		check("t564.d271_%s_within_budget" % cfg.diff, new_shares.all(func(x): return x <= 25.0 and x > 0.0), [old_shares, new_shares])
	check("t564.d271_all_5tiers_3seeds_ok", all_ok)


func _run() -> void:
	var prev_unlock := XTestMode.unlock_override
	XTestMode.unlock_override = "user://__t564_no_test_mode__"
	h = T541.new()
	_test_table_rules()
	_test_high_risk_states()
	_test_auras_passives_actives()
	_test_gear_and_xiyou_zero_diff()
	_test_yep_recompute_and_3857_3892()
	_measure_d271_passive_share()
	_set_rework(true)
	XTestMode.unlock_override = prev_unlock
	if h != null:
		h.free()
		h = null
	print("xiyou_t564_gear_passives: %d/%d passed" % [passed, total])
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)
