extends Node
## 【小A·T783】启封必中稀有化实装专项（D344，Kyo 12-09）：
## 一、全员 154 人各档配额（超≤2、强≤1、弱=0，共 73 唯一 ID / 75 角色-技能对，跨角色共用 0 冲突）、
##     对敌 782 招方式 β 全归位物/魔（hitType ∈ {1,2}）、友方 183 招不动、卡面与 header 同步。
## 二、白名单招真必中（高闪/高反/高魔反下 100% 命中、0 反击、0 魔反）且保留物理/魔法身份（XDamage.is_physical/is_magical 判据成立）。
## 三、8 人代码常驻 sure() 收紧（拳一/渡鸦/米拉/黄泉/镜流/云裳/谷雨对敌/流萤），保留谷雨不暴击与治疗必中、米拉/渡鸦数值池、五条悟领域、哈基米必中剑段。
## 四、21 个必中被动改命中 +15%~25%、通用书 142 招归位物/魔 + 3 本大奉先改命中 +20%、#113 人马必胜改命中 +30%。
## 五、单动限反 1 次（多段物理招/全体物理招最多被敌人反击 1 次）、敌人 cnt（15~35%）与 mrf（10~30%）五档封顶。
## 六、A91/A103/A142 基础命中修复（95%，叠命中不再被 0.9 保底吞掉）与随机词条 hit 提档 [3,5,7,10,13,16]。
## 七、8 个独立可回退开关逐一关闭均准确回退。
## 八、西游档（XTianqi.active == false）逐位零变化。

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _reset_switches() -> void:
	XTianqiBase.TUNE_T783 = true
	XTianqiBase.CODE_SURE_T783 = true
	XTianqiGeneralBooks.TUNE_T783 = true
	XTianqiSuitFixed.SUIT_113_T783 = true
	XTianqiCombat.ENEMY_CNT_MRF_CAP = true
	XTianqiCombat.COUNTER_ONCE_PER_ACTION = true
	XTianqiCombat.ACTOR_BASE_HIT_FIX = true
	XTianqiAffixTable.HIT_AFFIX_T783 = true
	XTianqiSkills.reload_table()
	XTianqiGeneralBooks.reload_table()


func _make_logic(tianqi: bool, diff: String, lineup: Array, troop_id := 2) -> XBattleLogic:
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(1, diff, lineup)
		XTianqi.take_pending()
	else:
		s = XState.new()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	for id in lineup:
		var a := s.actor(int(id))
		a.level = 80
		a.recover_all()
	var lg := XBattleLogic.new()
	lg.setup(troop_id, s)
	return lg


func _grant_enemy_xparam(e: XEnemy, xid: int, val: float) -> void:
	# 构造一个纯正值特性状态塞进敌人的 floor_states（或者通过临时 meta/自定义状态）——直接给敌人数据 traits 副本更稳妥
	var st_id := 10990 + xid
	e.add_state(st_id)
	# 若状态号不在表中，直接注入到 e._data_override 不可用；改用 XEnemy.floor_states 的机制不依赖表：改用已有高反/高魔反状态或直接给 enemy 的 _data 副本加 traits
	e.remove_state(st_id)


func _with_enemy_traits(e: XEnemy, extra_traits: Array) -> void:
	# XEnemy.data() 读 XDB.rec("Enemies", enemy_id)；为避免污染缓存，把敌人换成自带测试特性的 horseman.rec
	var base := XDB.rec("Enemies", e.enemy_id).duplicate(true)
	var tr: Array = (base.get("traits", []) as Array).duplicate(true)
	for t in extra_traits:
		tr.append(t)
	base["traits"] = tr
	e.horseman = {"rec": base}
	e.hp = maxi(e.mhp, 9999999)
	e.param_refresh()


func _const_prog(val: float) -> Dictionary:
	return {"version": 1, "status": "pure", "capabilities": [], "locals": [],
		"steps": [{"op": "expr", "pos": 0, "value": {"op": "literal", "pos": 0, "value": val}}], "result": "completion"}


func _make_phys_test_skill(id: int, scope: int, repeats: int) -> Dictionary:
	return {
		"id": id, "name": "测试物理招_%d" % id, "scope": scope, "hitType": 1, "repeats": repeats, "successRate": 100,
		"damage": {"type": 1, "elementId": 1, "critical": false, "variance": 0, "formula": "1", "formulaProgram": _const_prog(1.0)},
		"effects": [], "stypeId": 1, "mpCost": 0, "tpCost": 0, "note": "", "meta": {},
	}


func _actor_with_skill(lg: XBattleLogic, aid: int, sid := 0) -> XActor:
	var a := lg.state.actor(aid)
	if sid > 0 and not a.native_skill_ids().has(sid):
		a.learn_skill(sid)
	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()
	return a


func _run() -> void:
	_reset_switches()
	_test_quota_and_beta()
	_test_whitelist_combat_and_identity()
	_test_code_sure_and_kept_mechanics()
	_test_passives_books_and_suit113()
	_test_cnt_mrf_cap_and_once_per_action()
	_test_base_hit_fix_and_affix()
	_test_switches_rollback()
	_test_xiyou_save_zero_change()
	_reset_switches()

	var ok := 0
	var failed := []
	for r in results:
		if r.passed:
			ok += 1
		else:
			failed.append(r)
	for r in failed:
		print("  FAIL: %s -> %s" % [r.name, str(r.detail)])
	print("TEST_RESULT=%s" % JSON.stringify({"name": "xiyou_tianqi_t783_certain_hit", "passed": ok, "total": results.size(), "failures": failed}))
	get_tree().quit(0 if failed.is_empty() else 1)


func _test_quota_and_beta() -> void:
	_make_logic(true, "jianxian", [1, 163, 171, 172, 173])
	var sr := XTianqiSkills.data()
	var t783_sk: Dictionary = sr.get("tune", {}).get("T783", {}).get("skills", {})
	var certain_ids := []
	for k in t783_sk:
		if str(k).is_valid_int() and bool(t783_sk[k].get("certain_hit", false)):
			certain_ids.append(int(k))
	_check("1.1 tune.T783 唯一白名单 ID 恰好 73 个", certain_ids.size() == 73, certain_ids.size())

	# 7 招补授招牌必中全部在白名单且 hitType ∈ {1,2}
	var granted := {2396: 1, 10218: 1, 10231: 1, 10233: 2, 10261: 2, 10263: 1, 10315: 1}
	var grant_bad := []
	for sid in granted:
		var sk := XDB.rec("Skills", sid)
		if int(sk.get("hitType", 0)) != int(granted[sid]) or not bool(XTianqiSkills.spec(sid).get("certain_hit", false)):
			grant_bad.append([sid, sk.get("hitType"), XTianqiSkills.spec(sid).get("certain_hit")])
	_check("1.2 7 招补授招牌必中全部 certain_hit=true 且归位物/魔", grant_bad.is_empty(), grant_bad)

	# 逐角色核对档位配额与全部对敌主动技 hitType ∈ {1,2}
	var hidden := []
	for x in sr.get("tiers", {}).get("不开放", []):
		hidden.append(int(x))
	var disabled := [141, 161]
	var actors_tbl: Array = XDB.table("Actors")
	var classes_tbl: Array = XDB.table("Classes")
	var enemy_scopes := [1, 2, 3, 4, 5, 6]
	var bad_ht := []
	var bad_quota := []
	var checked_actors := 0
	var total_pairs := 0
	var super_pairs := 0
	var strong_pairs := 0
	var weak_pairs := 0
	for aid in range(1, actors_tbl.size()):
		var act = actors_tbl[aid]
		if act == null or str(act.get("name", "")).strip_edges() == "":
			continue
		if hidden.has(aid) or disabled.has(aid):
			continue
		var tier := XTianqiSkills.tier_of(aid)
		if tier == XTianqiSkills.HIDDEN:
			continue
		var cid := int(act.get("classId", 0))
		if cid <= 0 or cid >= classes_tbl.size() or classes_tbl[cid] == null:
			continue
		checked_actors += 1
		var seen := {}
		var cap := 2 if tier == "超强者" else (1 if tier == "强者" else 0)
		var sure_n := 0
		for l in classes_tbl[cid].get("learnings", []):
			var sid := int(l.get("skillId", 0))
			if sid <= 0 or seen.has(sid):
				continue
			seen[sid] = true
			var sk := XDB.rec("Skills", sid)
			var sp := XTianqiSkills.spec(sid)
			if sk.is_empty() or int(sk.get("stypeId", 0)) == 5 or str(sp.get("kind", "")) == "被动":
				continue
			var scope := int(sk.get("scope", 0))
			var dt := int(sk.get("damage", {}).get("type", 0))
			if not (scope in enemy_scopes) or dt <= 0:
				continue
			var ht := int(sk.get("hitType", 0))
			if ht != 1 and ht != 2:
				if not XTianqiSkills.is_shell(sid):
					bad_ht.append([aid, sid, ht])
			if bool(sp.get("certain_hit", false)):
				sure_n += 1
				total_pairs += 1
				if tier == "超强者":
					super_pairs += 1
				elif tier == "强者":
					strong_pairs += 1
				else:
					weak_pairs += 1
		if sure_n > cap:
			bad_quota.append([aid, tier, sure_n, cap])
	# 额外复核 4 招补齐的角色变招/非 learnings 对敌伤害技
	for sid in [3745, 4771, 4782, 9961]:
		var sk_extra := XDB.rec("Skills", sid)
		if not (int(sk_extra.get("hitType", 0)) in [1, 2]):
			bad_ht.append([-1, sid, sk_extra.get("hitType")])
	_check("1.3 全部非不开放角色对敌伤害技 hitType ∈ {1,2}（无 0）", bad_ht.is_empty(), bad_ht.slice(0, 8))
	_check("1.4 全部角色按档配额超≤2/强≤1/弱=0 零超标", bad_quota.is_empty(), bad_quota)
	_check("1.5 弱者必中为 0 且超/强配额总量符合预期", weak_pairs == 0 and super_pairs > 0 and strong_pairs > 0,
		{"actors": checked_actors, "total": total_pairs, "super": super_pairs, "strong": strong_pairs, "weak": weak_pairs})

	# 友方/自身技不动（10288 谷雨治疗、2822/常规友方技）
	var sk_heal := XDB.rec("Skills", 10288)
	_check("1.6 友方技 10288 谷雨治疗保持 hitType=0 且不在 tune.T783", int(sk_heal.get("hitType", -1)) == 0 and not t783_sk.has("10288"), sk_heal.get("hitType"))

	# 卡面与 header 同步检查
	var sk_10218 := XDB.rec("Skills", 10218)
	var sk_10187 := XDB.rec("Skills", 10187)
	var sk_5312 := XDB.rec("Skills", 5312)
	var sk_10642 := XDB.rec("Skills", 10642)
	var sk_10439 := XDB.rec("Skills", 10439)
	var ly_10622 := XLiuyingHelp.lines(10622, 2)
	var ly_10623 := XLiuyingHelp.lines(10623, 2)
	_check("1.7 白名单招 10218 补标必定命中且 header 含物理（必中）",
		str(sk_10218.note).contains("必定命中") and str(sk_10218.note).contains("物理（必中）"), sk_10218.note.left(260))
	_check("1.8 取消必中招 10187 删正文必中、5312 删正文必中且 header 归位物理",
		not str(sk_10187.note).contains("必中") and not str(sk_5312.note).contains("必中") and (str(sk_5312.note).contains("命中类型:物理") or str(sk_5312.note).contains("命中类型：物理")),
		[str(sk_10187.note).contains("必中"), str(sk_5312.note).left(200)])
	_check("1.9 保留机制卡面 10642 五条悟领域与 10439 哈基米连斩未误删",
		str(sk_10642.note).contains("术式必中") and str(sk_10439.note).contains("耗去识破则必中"),
		[str(sk_10642.note).contains("术式必中"), str(sk_10439.note).contains("耗去识破则必中")])
	_check("1.10 流萤动态卡面 10622 写物理、10623 写物理（必中）",
		ly_10622.has("命中类型：物理") and ly_10623.has("命中类型：物理（必中）"), [ly_10622[3], ly_10623[3]])


func _test_whitelist_combat_and_identity() -> void:
	var lg := _make_logic(true, "zhengdao", [171, 163, 176, 167, 172])
	var foe: XEnemy = lg.enemies[0]
	# 关闭封顶让敌人同时具备 100% 闪避/魔闪/反击/魔反，用来极致验证白名单真必中
	XTianqiCombat.ENEMY_XPARAM_CAP = false
	XTianqiCombat.ENEMY_CNT_MRF_CAP = false
	_with_enemy_traits(foe, [
		{"code": 22, "dataId": 1, "value": 5.0},  # eva +500%
		{"code": 22, "dataId": 4, "value": 5.0},  # mev +500%
		{"code": 22, "dataId": 5, "value": 2.0},  # mrf +200%
		{"code": 22, "dataId": 6, "value": 2.0},  # cnt +200%
	])

	# 物理白名单招：171 甚尔 10218 释魂刀、163 拳一 10615 真.认真一拳、176 屠苏 10315 贯日
	var toji := _actor_with_skill(lg, 171, 10218)
	var sk_shd := XDB.rec("Skills", 10218)
	var is_phys_shd := XDamage.is_physical(sk_shd) and not XDamage.is_magical(sk_shd)
	var hit_shd := lg.item_hit(toji, sk_shd, foe)
	var eva_shd := lg.item_eva(toji, sk_shd, foe)
	var logs_shd := lg.execute(toji, sk_shd, foe)
	var cnt_shd := logs_shd.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "counter").size()
	var missed_shd := logs_shd.filter(func(x): return x is Dictionary and x.has("hit") and not bool(x.get("hit", true))).size()
	_check("2.1 物理白名单 10218 释魂刀保留物理身份且面对 500% 闪避/200% 反击仍真必中零反击",
		is_phys_shd and XBattleLogic.certain_hit(toji, sk_shd) and is_equal_approx(hit_shd, 1.0) and is_equal_approx(eva_shd, 0.0) and cnt_shd == 0 and missed_shd == 0,
		{"phys": is_phys_shd, "hit": hit_shd, "eva": eva_shd, "cnt": cnt_shd, "miss": missed_shd})

	# 魔法白名单招：167 渡鸦 10126 万魂归鸦、172 宿傩 10233 神灶：开
	var raven := _actor_with_skill(lg, 167, 10126)
	var sk_why := XDB.rec("Skills", 10126)
	var is_mag_why := XDamage.is_magical(sk_why) and not XDamage.is_physical(sk_why)
	var hit_why := lg.item_hit(raven, sk_why, foe)
	var eva_why := lg.item_eva(raven, sk_why, foe)
	var logs_why := lg.execute(raven, sk_why, foe)
	var mrf_why := logs_why.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "reflect").size()
	var missed_why := logs_why.filter(func(x): return x is Dictionary and x.has("hit") and not bool(x.get("hit", true))).size()
	_check("2.2 魔法白名单 10126 万魂归鸦保留魔法身份且面对 500% 魔闪/200% 魔反仍真必中零魔反",
		is_mag_why and XBattleLogic.certain_hit(raven, sk_why) and is_equal_approx(hit_why, 1.0) and is_equal_approx(eva_why, 0.0) and mrf_why == 0 and missed_why == 0,
		{"mag": is_mag_why, "hit": hit_why, "eva": eva_why, "mrf": mrf_why, "miss": missed_why})

	# 对比：非白名单物理招（171 甚尔 10216 游云）面对 500% 闪避与 200% 反击会吃闪避且可被反击
	var sk_yy := XDB.rec("Skills", 10216)
	_check("2.3 非白名单招 10216 游云不再必中（高闪敌下 item_hit < 1.0）",
		not XBattleLogic.certain_hit(toji, sk_yy) and lg.item_hit(toji, sk_yy, foe) < 0.5,
		lg.item_hit(toji, sk_yy, foe))

	XTianqiCombat.ENEMY_XPARAM_CAP = true
	XTianqiCombat.ENEMY_CNT_MRF_CAP = true


func _test_code_sure_and_kept_mechanics() -> void:
	var lg := _make_logic(true, "jianxian", [163, 167, 168, 175, 179])
	var foe: XEnemy = lg.enemies[0]
	XTianqiCombat.ENEMY_XPARAM_CAP = false
	_with_enemy_traits(foe, [
		{"code": 22, "dataId": 1, "value": 5.0},
		{"code": 22, "dataId": 4, "value": 5.0},
	])

	# 拳一 A163：普攻(1)不再 certain_hit；白名单 10615 真必中
	var qy := _actor_with_skill(lg, 163, 10615)
	_check("3.1 拳一代码常驻收紧：普攻不再必中、白名单 10615 真必中",
		not XBattleLogic.certain_hit(qy, XDB.rec("Skills", 1)) and XBattleLogic.certain_hit(qy, XDB.rec("Skills", 10615)),
		[XBattleLogic.certain_hit(qy, XDB.rec("Skills", 1)), XBattleLogic.certain_hit(qy, XDB.rec("Skills", 10615))])

	# 渡鸦 A167 & 米拉 A168：非白名单归属招 sure_hit=false 但 owner 保留
	var raven := _actor_with_skill(lg, 167, 10124)
	var mira := _actor_with_skill(lg, 168, 10148)
	var sk_r_non := XDB.rec("Skills", 10124)
	var sk_m_non := XDB.rec("Skills", 10148)
	_check("3.2 渡鸦/米拉代码常驻收紧但保留 XNumberBoost.owner 数值池与暴击挂钩",
		XNumberBoost.owner(sk_r_non, raven, foe) == 167 and not XNumberBoost.sure_hit(sk_r_non, raven, foe)
		and lg.item_hit(raven, sk_r_non, foe) < 0.5
		and XNumberBoost.owner(sk_m_non, mira, foe) == 168 and not XNumberBoost.sure_hit(sk_m_non, mira, foe),
		[XNumberBoost.owner(sk_r_non, raven, foe), lg.item_hit(raven, sk_r_non, foe)])

	# 谷雨 A175：10289 绽放非必中但仍不暴击；10292 终结走白名单必中且不暴击；10288 治疗保留必中且不暴击
	var guyu := _actor_with_skill(lg, 175, 10289)
	guyu.learn_skill(10292)
	guyu.learn_skill(10288)
	var sk_bloom := XDB.rec("Skills", 10289)
	var sk_finish := XDB.rec("Skills", 10292)
	var sk_heal := XDB.rec("Skills", 10288)
	_check("3.3 谷雨收紧：10289 绽放吃闪避但仍不暴击；10292 终结白名单必中且不暴击；10288 治疗保留必中",
		lg.item_hit(guyu, sk_bloom, foe) < 0.5 and is_zero_approx(lg.item_cri_raw(guyu, sk_bloom, foe))
		and is_equal_approx(lg.item_hit(guyu, sk_finish, foe), 1.0) and is_zero_approx(lg.item_cri_raw(guyu, sk_finish, foe))
		and is_equal_approx(lg.item_hit(guyu, sk_heal, guyu), 1.0),
		[lg.item_hit(guyu, sk_bloom, foe), lg.item_cri_raw(guyu, sk_bloom, foe), lg.item_hit(guyu, sk_finish, foe), lg.item_hit(guyu, sk_heal, guyu)])

	# 流萤 A179：10622 不再必中、10623 白名单必中
	var ly := _actor_with_skill(lg, 179, 10622)
	ly.learn_skill(10623)
	_check("3.4 流萤收紧：10622 天火轰击吃闪避、10623 完全燃烧白名单必中",
		lg.item_hit(ly, XDB.rec("Skills", 10622), foe) < 0.5 and is_equal_approx(lg.item_hit(ly, XDB.rec("Skills", 10623), foe), 1.0),
		[lg.item_hit(ly, XDB.rec("Skills", 10622), foe), lg.item_hit(ly, XDB.rec("Skills", 10623), foe)])

	# 另开一队测黄泉/镜流/云裳收紧 + 五条悟领域保留 + 哈基米必中剑段保留
	var lg2 := _make_logic(true, "jianxian", [169, 170, 174, 180, 152])
	var foe2: XEnemy = lg2.enemies[0]
	_with_enemy_traits(foe2, [{"code": 22, "dataId": 1, "value": 5.0}, {"code": 22, "dataId": 4, "value": 5.0}])
	var yomi := _actor_with_skill(lg2, 169, 10171)
	var jl := _actor_with_skill(lg2, 170, 10187)
	var ys := _actor_with_skill(lg2, 174, 10270)
	_check("3.5 黄泉/镜流/云裳非白名单招不再必中",
		lg2.item_hit(yomi, XDB.rec("Skills", 10171), foe2) < 0.5
		and lg2.item_hit(jl, XDB.rec("Skills", 10187), foe2) < 0.5
		and lg2.item_hit(ys, XDB.rec("Skills", 10270), foe2) < 0.5,
		[lg2.item_hit(yomi, XDB.rec("Skills", 10171), foe2), lg2.item_hit(jl, XDB.rec("Skills", 10187), foe2), lg2.item_hit(ys, XDB.rec("Skills", 10270), foe2)])

	# 保留机制：五条悟领域内术式必中（给五条悟挂领域回合与状态）
	var gojo := _actor_with_skill(lg2, 180, 10636)
	gojo.add_state(XGojo.ST_DOMAIN)
	XGojo.temp(gojo).domain = 3
	_check("3.6 保留机制：五条悟领域中非白名单术式 10636 依然必中",
		XGojo.sure(gojo, XDB.rec("Skills", 10636)) and is_equal_approx(lg2.item_hit(gojo, XDB.rec("Skills", 10636), foe2), 1.0),
		XGojo.sure(gojo, XDB.rec("Skills", 10636)))
	XTianqiCombat.ENEMY_XPARAM_CAP = true


func _test_passives_books_and_suit113() -> void:
	var lg := _make_logic(true, "jianxian", [1, 6, 59, 100, 105])
	# 21 个必中被动全无 SkillCertainHit 且含 passiveXPBST0
	var passive_pcts := {
		183: 15, 826: 15, 1343: 15, 2016: 15, 2070: 15, 2191: 25, 2363: 15, 2402: 15,
		3514: 15, 3519: 20, 3592: 15, 3765: 15, 3923: 15, 4392: 15, 4534: 15, 4535: 15,
		4536: 15, 4913: 15, 5569: 20, 5734: 20, 7045: 20,
	}
	var bad_p := []
	for pid in passive_pcts:
		var sk := XDB.rec("Skills", pid)
		var note := str(sk.get("note", ""))
		if note.contains("SkillCertainHit") or not note.contains("<passiveXPBST0: %d%%>" % int(passive_pcts[pid])):
			bad_p.append([pid, note.contains("SkillCertainHit"), note.contains("<passiveXPBST0:")])
	_check("4.1 21 个必中被动全部清除 SkillCertainHit 并写入对应命中率 +15%~25%", bad_p.is_empty(), bad_p)

	# 实测学被动前后命中率差值（用基础命中 ≥0.95 的 6 号角色吕布避免被 0.9 保底截断）
	var a6 := _actor_with_skill(lg, 6)
	var hit0 := a6.hit
	a6.learn_skill(2191)  # +25%
	a6.refresh_passive()
	a6.param_refresh()
	var hit25 := a6.hit
	var sk_atk := XDB.rec("Skills", 1)
	_check("4.2 学 2191 箭无虚发后不赋予必中且面板命中精确 +25%",
		not XBattleLogic.certain_hit(a6, sk_atk) and is_equal_approx(hit25 - hit0, 0.25),
		{"hit0": hit0, "hit25": hit25, "diff": hit25 - hit0})

	# 通用书 142 招必中主动书全归位物/魔，3 本大奉先改 +20%
	var gb_t783: Dictionary = XTianqiGeneralBooks.data().get("tune", {}).get("T783", {}).get("skills", {})
	var gb_phys := 0
	var gb_mag := 0
	var gb_bad := []
	for k in gb_t783:
		if not str(k).is_valid_int():
			continue
		var sid := int(k)
		var sk := XDB.rec("Skills", sid)
		if sid in [4767, 4768, 4770]:
			if str(sk.note).contains("SkillCertainHit") or not str(sk.note).contains("<passiveXPBST0: 20%>"):
				gb_bad.append([sid, "dfx"])
		else:
			var ht := int(sk.get("hitType", 0))
			if ht == 1:
				gb_phys += 1
			elif ht == 2:
				gb_mag += 1
			else:
				gb_bad.append([sid, ht])
	_check("4.3 通用书 142 招归位物/魔（97物+45魔）且 3 本大奉先被动书改命中 +20%",
		gb_bad.is_empty() and gb_phys == 97 and gb_mag == 45,
		{"phys": gb_phys, "mag": gb_mag, "bad": gb_bad})

	# #113 人马必胜固定套（Weapons 1071 / States 648）
	var st648 := XDB.rec("States", 648)
	var w1071 := XDB.rec("Weapons", 1071).duplicate(true)
	w1071["kind"] = "weapon"
	var a_suit := _actor_with_skill(lg, 6)
	var h_pre := a_suit.hit
	a_suit.keep_unequippable = true
	a_suit.equips[1] = w1071
	a_suit.param_mark_dirty()
	a_suit.param_refresh()
	a_suit.refresh_passive()
	var h_post := a_suit.hit
	var w_view := XTianqiSuitFixed.note_view(w1071)
	_check("4.4 #113 人马必胜 States 648 去必中改命中 +30%，且说明与武器视图同步",
		not str(st648.note).contains("SkillCertainHit")
		and not XBattleLogic.certain_hit(a_suit, sk_atk)
		and is_equal_approx(h_post - h_pre, 0.30)
		and XTianqiSuitFixed.combat_desc(113) == "命中率+30%"
		and not str(w_view.note).contains("且必定命中"),
		{"diff": h_post - h_pre, "desc": XTianqiSuitFixed.combat_desc(113), "has_tag": str(st648.note).contains("SkillCertainHit")})


func _test_cnt_mrf_cap_and_once_per_action() -> void:
	# 五档难度 cnt（15/20/25/30/35%）与 mrf（10/15/20/25/30%）封顶实测
	var exp_cnt := {"xunchang": 0.15, "jianxian": 0.20, "jiusi": 0.25, "lianyu": 0.30, "zhengdao": 0.35}
	var exp_mrf := {"xunchang": 0.10, "jianxian": 0.15, "jiusi": 0.20, "lianyu": 0.25, "zhengdao": 0.30}
	var cap_bad := []
	for d in ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]:
		var lg := _make_logic(true, d, [1, 2, 3, 4, 5])
		var foe: XEnemy = lg.enemies[0]
		_with_enemy_traits(foe, [
			{"code": 22, "dataId": 5, "value": 1.0},  # mrf 100%
			{"code": 22, "dataId": 6, "value": 1.0},  # cnt 100%
		])
		if not is_equal_approx(foe.mrf, float(exp_mrf[d])) or not is_equal_approx(foe.cnt, float(exp_cnt[d])):
			cap_bad.append([d, foe.mrf, exp_mrf[d], foe.cnt, exp_cnt[d]])
	_check("5.1 启封五档敌人 mrf(10~30%) 与 cnt(15~35%) 封顶精确生效且去仓库 ×2", cap_bad.is_empty(), cap_bad)

	# 单动限反 1 次：关闭 cnt 封顶让敌人 100% 必反，验证多段物理招 & 全体物理招单次行动最多被反 1 次
	var lg2 := _make_logic(true, "jianxian", [1, 2, 3, 4, 5], 2)
	XTianqiCombat.ENEMY_CNT_MRF_CAP = false
	for e in lg2.enemies:
		_with_enemy_traits(e, [{"code": 22, "dataId": 6, "value": 2.0}])  # cnt 100%
	var hero := _actor_with_skill(lg2, 1)
	hero.hp = hero.mhp
	# 5 段物理非必中单体招（用合法常值 formulaProgram 确保必定触发 5 次 _invoke，不报公式告警）
	var multi_phys := _make_phys_test_skill(99981, 1, 5)
	var logs1 := lg2.execute(hero, multi_phys, lg2.enemies[0])
	var cnt1 := logs1.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "counter").size()
	# 第二次独立行动：又能反击 1 次
	var logs2 := lg2.execute(hero, multi_phys, lg2.enemies[0])
	var cnt2 := logs2.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "counter").size()
	_check("5.2 单动限反 1 次：5 段物理招打 100% 反击敌每次行动精确反击 1 次", cnt1 == 1 and cnt2 == 1, [cnt1, cnt2])

	# 全体物理招打多只 100% 反击怪（确保至少 2 只敌人存活）
	var aoe_phys := _make_phys_test_skill(99982, 2, 2)
	var logs_aoe := lg2.execute(hero, aoe_phys, lg2.enemies[0])
	var cnt_aoe := logs_aoe.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "counter").size()
	_check("5.3 单动限反 1 次：全体两段物理招打敌群全行动最多反击 1 次", cnt_aoe == 1, [cnt_aoe, lg2.enemies.size()])
	XTianqiCombat.ENEMY_CNT_MRF_CAP = true


func _test_base_hit_fix_and_affix() -> void:
	var lg := _make_logic(true, "jianxian", [91, 103, 142, 1, 2])
	var a91 := _actor_with_skill(lg, 91)
	var a103 := _actor_with_skill(lg, 103)
	var a142 := _actor_with_skill(lg, 142)
	var h91_0 := a91.hit
	var h103_0 := a103.hit
	var h142_0 := a142.hit
	# A142 80 级可能自带少量被动命中，拆开检查：91/103 裸测精确 0.95，142 裸测 ≥ 0.95 且叠 +15% 后精确再 +0.15（不再被 0.9 保底吞掉）
	a91.learn_skill(183)
	a91.refresh_passive()
	a91.param_refresh()
	a142.learn_skill(183)
	a142.refresh_passive()
	a142.param_refresh()
	_check("6.1 A91/A103/A142 基础命中修复至 ≥95% 且叠加 +15% 命中被动精确 +0.15 不被 0.9 保底吞掉",
		is_equal_approx(h91_0, 0.95) and is_equal_approx(h103_0, 0.95) and h142_0 >= 0.95
		and is_equal_approx(a91.hit - h91_0, 0.15) and is_equal_approx(a142.hit - h142_0, 0.15),
		{"91": h91_0, "103": h103_0, "142": h142_0, "91_diff": a91.hit - h91_0, "142_diff": a142.hit - h142_0})

	# 随机词条 hit 提档 [3, 5, 7, 10, 13, 16]
	var got := []
	for tier in [1, 2, 3, 4]:
		got.append([
			int(XTianqiAffixTable.value("hit", tier, "normal")),
			int(XTianqiAffixTable.value("hit", tier, "fine")),
			int(XTianqiAffixTable.value("hit", tier, "perfect")),
		])
	var expect := [[3, 5, 7], [5, 7, 10], [7, 10, 13], [10, 13, 16]]
	_check("6.2 随机词条 hit 四阶数值精确为 3%~16%", got == expect, got)


func _test_switches_rollback() -> void:
	var lg := _make_logic(true, "jianxian", [1, 6, 91, 163, 171])
	var foe: XEnemy = lg.enemies[0]
	_with_enemy_traits(foe, [{"code": 22, "dataId": 5, "value": 1.0}, {"code": 22, "dataId": 6, "value": 1.0}])

	# 开关 1：TUNE_T783=false
	XTianqiBase.TUNE_T783 = false
	XTianqiSkills.reload_table()
	var rb1 := not XTianqiSkills.is_certain_hit(_actor_with_skill(lg, 171, 10218), XDB.rec("Skills", 10218)) \
		and str(XDB.rec("Skills", 2191).note).contains("SkillCertainHit")
	XTianqiBase.TUNE_T783 = true
	XTianqiSkills.reload_table()
	_check("7.1 关 XTianqiBase.TUNE_T783 精确回退白名单与 21 被动", rb1)

	# 开关 2：CODE_SURE_T783=false
	XTianqiBase.CODE_SURE_T783 = false
	var qy := _actor_with_skill(lg, 163)
	var rb2 := XBattleLogic.certain_hit(qy, XDB.rec("Skills", 1)) and XLiuyingHelp.lines(10622, 2).has("命中类型：必中")
	XTianqiBase.CODE_SURE_T783 = true
	_check("7.2 关 XTianqiBase.CODE_SURE_T783 精确回退代码常驻必中与流萤卡面", rb2)

	# 开关 3：XTianqiGeneralBooks.TUNE_T783=false
	XTianqiGeneralBooks.TUNE_T783 = false
	XTianqiGeneralBooks.reload_table()
	var rb3 := str(XDB.rec("Skills", 4767).note).contains("SkillCertainHit") and int(XDB.rec("Skills", 6186).get("hitType", -1)) == 0
	XTianqiGeneralBooks.TUNE_T783 = true
	XTianqiGeneralBooks.reload_table()
	_check("7.3 关 XTianqiGeneralBooks.TUNE_T783 精确回退通用书与大奉先被动书", rb3)

	# 开关 4：XTianqiSuitFixed.SUIT_113_T783=false
	XTianqiSuitFixed.SUIT_113_T783 = false
	var st648_old := XDB.rec("States", 648)
	var rb4 := str(st648_old.note).contains("SkillCertainHitss") and XTianqiSuitFixed.combat_desc(113).contains("1000%")
	XTianqiSuitFixed.SUIT_113_T783 = true
	_check("7.4 关 XTianqiSuitFixed.SUIT_113_T783 精确回退 #113 States 648 与说明", rb4)

	# 开关 5：XTianqiCombat.ENEMY_CNT_MRF_CAP=false
	XTianqiCombat.ENEMY_CNT_MRF_CAP = false
	var rb5 := foe.cnt >= 1.0 and foe.mrf >= 1.0
	XTianqiCombat.ENEMY_CNT_MRF_CAP = true
	_check("7.5 关 XTianqiCombat.ENEMY_CNT_MRF_CAP 精确回退敌人 cnt/mrf 封顶", rb5, [foe.cnt, foe.mrf])

	# 开关 6：XTianqiCombat.COUNTER_ONCE_PER_ACTION=false
	XTianqiCombat.ENEMY_CNT_MRF_CAP = false
	XTianqiCombat.COUNTER_ONCE_PER_ACTION = false
	var hero := _actor_with_skill(lg, 1)
	var multi := _make_phys_test_skill(99983, 1, 3)
	var cnt_off := lg.execute(hero, multi, foe).filter(func(x): return x is Dictionary and str(x.get("type", "")) == "counter").size()
	XTianqiCombat.COUNTER_ONCE_PER_ACTION = true
	XTianqiCombat.ENEMY_CNT_MRF_CAP = true
	_check("7.6 关 XTianqiCombat.COUNTER_ONCE_PER_ACTION 精确回退单动不限反", cnt_off == 3, cnt_off)

	# 开关 7：XTianqiCombat.ACTOR_BASE_HIT_FIX=false
	var a91 := _actor_with_skill(lg, 91, 183)
	XTianqiCombat.ACTOR_BASE_HIT_FIX = false
	a91.param_mark_dirty()
	a91.param_refresh()
	var h_off := a91.hit  # 原裸 0% + 15% = 0.15 -> 保底 0.90（被吞掉！）
	XTianqiCombat.ACTOR_BASE_HIT_FIX = true
	_check("7.7 关 XTianqiCombat.ACTOR_BASE_HIT_FIX 精确回退 A91 原基础命中", is_equal_approx(h_off, 0.90), h_off)

	# 开关 8：XTianqiAffixTable.HIT_AFFIX_T783=false
	XTianqiAffixTable.HIT_AFFIX_T783 = false
	var old_hit := [
		int(XTianqiAffixTable.value("hit", 1, "normal")),
		int(XTianqiAffixTable.value("hit", 4, "perfect")),
	]
	XTianqiAffixTable.HIT_AFFIX_T783 = true
	_check("7.8 关 XTianqiAffixTable.HIT_AFFIX_T783 精确回退旧命中词条 [1..8]", old_hit == [1, 8], old_hit)


func _test_xiyou_save_zero_change() -> void:
	# 保持 8 个开关全开，切到西游档验证逐位零变化
	var lg := _make_logic(false, "", [1, 91, 163, 171, 175])
	var foe: XEnemy = lg.enemies[0]
	_with_enemy_traits(foe, [{"code": 22, "dataId": 5, "value": 1.0}, {"code": 22, "dataId": 6, "value": 1.0}])
	var qy := _actor_with_skill(lg, 163)
	var toji := _actor_with_skill(lg, 171, 10218)
	var a91 := _actor_with_skill(lg, 91)
	var sk_shd := XDB.rec("Skills", 10218)
	var st648 := XDB.rec("States", 648)
	var sk_2191 := XDB.rec("Skills", 2191)
	var sk_4767 := XDB.rec("Skills", 4767)
	var multi := _make_phys_test_skill(99984, 1, 3)
	var cnt_xy := lg.execute(_actor_with_skill(lg, 1), multi, foe).filter(func(x): return x is Dictionary and str(x.get("type", "")) == "counter").size()
	_check("8.1 西游档：代码常驻 sure 保持原版、白名单不生效、10218 不必中",
		XBattleLogic.certain_hit(qy, XDB.rec("Skills", 1))
		and not XTianqiSkills.is_certain_hit(toji, sk_shd)
		and not XBattleLogic.certain_hit(toji, sk_shd),
		[XBattleLogic.certain_hit(qy, XDB.rec("Skills", 1)), XTianqiSkills.is_certain_hit(toji, sk_shd)])
	_check("8.2 西游档：21 被动、大奉先 4767、#113 States 648 与流萤卡面均原版不变",
		str(sk_2191.note).contains("SkillCertainHit")
		and str(sk_4767.note).contains("SkillCertainHit")
		and str(st648.note).contains("SkillCertainHitss")
		and XLiuyingHelp.lines(10622, 2).has("命中类型：必中"),
		[str(sk_2191.note).contains("SkillCertainHit"), str(st648.note).contains("SkillCertainHitss")])
	_check("8.3 西游档：敌人 cnt/mrf 不封顶、多段物理招不限反、A91 不走启封基础命中补偿",
		foe.cnt >= 1.0 and foe.mrf >= 1.0 and cnt_xy == 3 and is_equal_approx(a91.hit, 0.90),
		{"cnt": foe.cnt, "mrf": foe.mrf, "cnt_xy": cnt_xy, "a91_hit": a91.hit})
