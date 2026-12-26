extends Node
## 天启篇五条悟 180（XGojo）第一期专项：
## 一、数据：角色、职业、技能、状态、进阶行补进表里；素材路径；天启篇以外停用、图鉴不列；天启篇名单暂列「不开放」（等最强之名）。
## 二、苍印赫印：苍类、赫类加印，上限 3；反转术式加赫印；领域里另加对面的印；进阶四展开领域各 +1。
## 三、茈：要两种印、形状看上一个术式（苍→收、赫→放），技能列表只列当前形状；对数取较少的一个、系数按表；施放后清空。
## 四、六眼：交替时苍、赫不耗魔法；同类照扣。无下限：每回合一次、花 1 苍印拦下敌人单体攻击。
## 五、领域信息过载（敌人才判）、术式必中；黑闪回魔法 10%、觉醒中咒力打击补较少的印；自动反转每场一次；进阶二茈·放的防御钩子。
## 六、开关：ENABLED 关掉不补数据。
## 七、眼罩是正常法宝（T913）：1 级、胜利经验与喂入升级、读表属性、浸染系数、满盈、方桌仓库与读档保级、不掷词条；本命表全部底本运行时都有等级和每级属性。

const GOJO := 180
var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	XMessageBox.auto = true
	seed(20261112)
	XTianqiSkills.reload_table()
	XGojo.unlock_override = 1  # 默认按已解锁最强之名（不读本机配置）；解锁的专门检查见 _unlock
	_data()
	_marks()
	_purple()
	_six_eyes_infinity()
	_domain_flash()
	_real_turns()
	_purple_segments()
	_unlock()
	_fabao()
	_fabao_all_benming()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _state() -> XState:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var lineup := [w[0], w[1], w[2]]
	var s := XTianqi.start_new_game(3, "lianyu", lineup)
	XTianqi.take_pending()
	XState.current = s
	for id in lineup + [GOJO]:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	_check("in_battle_slots", s.battle_slots.has(GOJO), s.battle_slots)
	return s


func _gojo(s: XState) -> XActor:
	var a: XActor = s.actor(GOJO)
	a.change_level(99)
	for id in XGojo.ADV:
		a.learn_skill(id)
	a.refresh_passive()
	return a


func _logic(s: XState) -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	return lg


func _cast(lg: XBattleLogic, a, id: int) -> void:
	var sk := XDB.rec("Skills", id)
	XGojo.begin(lg, a, sk)
	XGojo.finish(lg, a, sk)


func _data() -> void:
	XState.current = null
	var actor := XDB.rec("Actors", GOJO)
	_check("actor", str(actor.get("name", "")) == "五条悟" and int(actor.classId) == XGojo.CLASS and str(actor.note).contains("<Replace Attack: 10634>"), actor.get("name"))
	var cls := XDB.rec("Classes", XGojo.CLASS)
	var learned: Array = cls.get("learnings", []).map(func(l): return int(l.skillId))
	_check("class_learnings", learned.has(XGojo.PURPLE_IN) and learned.has(XGojo.DOMAIN) and learned.has(XBlackFlash.SKILL) and learned.has(XGojo.AWAKENING), learned)
	var mat99: float = float(cls.params[4][50])
	var atk99: float = float(cls.params[2][50])
	_check("class_mat_main", mat99 > atk99, [mat99, atk99])
	var names := []
	for id in range(XGojo.FIRST_SKILL, XGojo.LAST_SKILL + 1):
		names.append(str(XDB.rec("Skills", id).get("name", "")))
	_check("skills", not names.has("") and names[0] == "咒力打击" and names[6] == "虚式「茈」·收", names)
	_check("states", str(XDB.rec("States", XGojo.ST_BLUE + 2).get("name", "")) == "苍印·三" and str(XDB.rec("States", XGojo.ST_SLOW).get("name", "")) == "赫·减速")
	var row = XAdvance.rows().filter(func(r): return int(r.actor) == GOJO)
	_check("advance_rows", row.size() == 2 and (row[0].learn as Array).has(1240) and (row[1].learn as Array).has(XGojo.ADV[3]), row.size())  # 试炼版两阶（XTianqiGojoTrial；四阶在 xiyou_gojo_trials 的开关检查）
	_check("art", XDB.img_path("sv_actors", "Codex_Gojo_SV") != "" and XDB.img_path("characters", "$Codex_Gojo_Walk") != "" and XDB.img_path("faces", "Codex_Gojo_Face") != "")
	var icon_ids := [int(XDB.rec("Skills", XGojo.STRIKE).iconIndex), int(XDB.rec("Skills", XGojo.ADV[3]).iconIndex), int(XDB.rec("Armors", XGojo.ARMOR).iconIndex), int(XDB.rec("States", XGojo.ST_BLUE).iconIndex)]
	_check("art_icon_ids", icon_ids == [XGojo.ICON_BASE + 2, XGojo.ICON_BASE + 10, XGojo.ICON_BASE + 18, XGojo.ICON_BASE + 3], icon_ids)
	var missing := []
	for n in range(2, 19):
		var tex := XUI.icon_texture(XGojo.ICON_BASE + n)
		if tex == null or tex.get_size() != Vector2(128, 128):
			missing.append(n)
	_check("art_icons_load", missing.is_empty(), missing)
	_check("art_domain_bg", ResourceLoader.exists(XGojo.DOMAIN_BG))
	_check("hidden_outside", XImportedBalance.is_disabled_actor(GOJO) and XImportedBalance.is_hidden_actor(GOJO) and not XActorBook.index_ids().has(GOJO))
	XGojo.unlock_override = 0
	_check("locked_closed", XTianqiSkills.tier_of(GOJO, true) == "" and not XTianqi.pool("lianyu")[XTier.SUPER].has(GOJO) and XGojo.locked(GOJO))
	XGojo.unlock_override = 1
	var pool := XTianqi.pool("lianyu")
	_check("unlocked_pool", XTianqiSkills.tier_of(GOJO, true) == XTier.SUPER and pool[XTier.SUPER].has(GOJO) and not XTianqi.pool("jianxian").get(XTier.SUPER, []).has(GOJO), pool[XTier.SUPER])
	_check("main_tier_hidden", XTier.tier_of(GOJO) == "" and not XTier.ids(XTier.SUPER).has(GOJO))
	var armor := XDB.rec("Armors", XGojo.ARMOR)
	_check("blindfold_rec", str(armor.get("name", "")) == "眼罩" and int(armor.etypeId) == 13 and str(armor.note).contains("<req_actors: 180>"))
	var s := _state()
	_check("tianqi_join", s.party.has(GOJO) and not XImportedBalance.is_disabled_actor(GOJO))
	_check("join_blindfold", XGojo.wears_blindfold(s.actor(GOJO)), s.actor(GOJO).equips)
	var a := _gojo(s)
	_check("attack_replaced", a.attack_skill_id() == XGojo.STRIKE)
	_check("skill_ids", a.skill_ids.has(XGojo.DOMAIN) and a.skill_ids.has(XGojo.SIX_EYES), a.skill_ids.size())
	var blue := XDB.rec("Skills", XGojo.BLUE)
	_check("blue_cost_pct", is_equal_approx(float(XBattleLogic.note_costs(blue).get("mpCostPer", 0.0)), 0.1), XBattleLogic.note_costs(blue))
	_check("max_cooldown", str(XDB.rec("Skills", XGojo.RED_MAX).meta.get("Cooldown", "")).strip_edges() == "3" and str(XDB.rec("Skills", XGojo.DOMAIN).meta.get("Cooldown", "")).strip_edges() == "6")
	_check("strongest_tag", str(XDB.rec("Skills", XGojo.STRONGEST).meta.get("passiveHarmRi", "")) == ("15" if XTianqiBase.TUNE_T643 else "10"))  # T643（D305）：10→15 保第 7 名梯距


func _marks() -> void:
	var s := _state()
	var a := _gojo(s)
	var lg := _logic(s)
	_cast(lg, a, XGojo.BLUE)
	_check("blue_1", XGojo.marks(a) == [1, 0] and a.state_ids.has(XGojo.ST_BLUE), XGojo.marks(a))
	_cast(lg, a, XGojo.RED_MAX)
	_check("red_max_2", XGojo.marks(a) == [1, 2] and a.state_ids.has(XGojo.ST_RED + 1) and not a.state_ids.has(XGojo.ST_RED), XGojo.marks(a))
	_cast(lg, a, XGojo.RED_MAX)
	_check("cap_3", XGojo.marks(a) == [1, 3], XGojo.marks(a))
	_cast(lg, a, XGojo.REVERSE)
	_check("reverse_red_keeps_last", XGojo.marks(a) == [1, 3] and str(XGojo.temp(a).last) == "red")
	XGojo.temp(a).blue = 0
	XGojo.temp(a).red = 0
	_cast(lg, a, XGojo.DOMAIN)
	_check("domain_adv4", XGojo.marks(a) == [1, 1] and XGojo.active_domain(a) and a.state_ids.has(XGojo.ST_DOMAIN), XGojo.marks(a))
	_cast(lg, a, XGojo.BLUE)
	_check("domain_extra", XGojo.marks(a) == [2, 2], XGojo.marks(a))
	for i in range(3):
		lg.end_turn()
	_check("domain_ends", not XGojo.active_domain(a) and not a.state_ids.has(XGojo.ST_DOMAIN))
	a.add_new_state(1)
	_check("death_clears", XGojo.marks(a) == [0, 0])
	lg.end_battle(0)


func _purple() -> void:
	var s := _state()
	var a := _gojo(s)
	var lg := _logic(s)
	var p_in := XDB.rec("Skills", XGojo.PURPLE_IN)
	var p_out := XDB.rec("Skills", XGojo.PURPLE_OUT)
	_check("purple_needs_marks", not XGojo.meets(a, p_in) and not XGojo.meets(a, p_out))
	_cast(lg, a, XGojo.BLUE_MAX)
	_cast(lg, a, XGojo.RED_MAX)
	_cast(lg, a, XGojo.BLUE)
	_check("shape_in_after_blue", XGojo.shape(a) == XGojo.PURPLE_IN and XGojo.meets(a, p_in) and not XGojo.meets(a, p_out) and XGojo.listed(a, p_in) and not XGojo.listed(a, p_out))
	var shown: Array = lg.battle_skills(a).map(func(sk): return int(sk.id))
	_check("battle_list_one_shape", shown.has(XGojo.PURPLE_IN) and not shown.has(XGojo.PURPLE_OUT), shown)
	_cast(lg, a, XGojo.RED)
	_check("shape_out_after_red", XGojo.shape(a) == XGojo.PURPLE_OUT and XGojo.pairs(a) == 3)
	var b: XBattler = lg.enemies[0]
	XGojo.begin(lg, a, p_out)
	var v := XGojo.formula(a, b, p_out)
	# T191（D200）gojo_pairs 10.8 取整成 11；T209（D209）3 对合计 18（原 17，协调 11-18 改）、分 4 段（gojo_hits 4），每段公式值＝18÷4；TUNE_D209 关掉回 11 一段
	# T496（D287）：3 对合计 18 → 9（D287 叠在 D209 后，关 D209 时 D287 照样写 9、一段）
	var purple_total := 9.0 if XTianqiBase.TUNE_D287 else (18.0 if XTianqiBase.TUNE_D209 else 11.0)
	var purple_each := purple_total / 4.0 if XTianqiBase.TUNE_D209 else purple_total
	_check("purple_out_3", is_equal_approx(v, a.mat * purple_each), [v, a.mat])
	var via: Dictionary = XFormulaExecution.run_item(p_out, a, b, {})
	_check("purple_pipeline", via.available and is_equal_approx(float(via.value), a.mat * purple_each), via)
	XGojo.finish(lg, a, p_out)
	_check("purple_clears_blindfold", XGojo.marks(a) == [1, 1] and not a.state_ids.has(XGojo.ST_BLUE + 2), XGojo.marks(a))
	XGojo.temp(a).blue = 1
	XGojo.temp(a).red = 3
	XGojo.temp(a).last = "blue"
	XGojo.begin(lg, a, p_in)
	_check("purple_in_1", is_equal_approx(XGojo.formula(a, b, p_in), a.mat * (1.0 if XTianqiBase.TUNE_T643 else 2.0)))  # T191 1.8 取整成 2；T643 10640 拆 2 段每段 1（合计仍 2）
	XGojo.cast = {}
	var red := XDB.rec("Skills", XGojo.RED)
	_check("red_table_coef", is_equal_approx(XTianqiSkills.formula(a, b, red), a.mat * 4.0))  # T191（D200）卡上 3.6 取整成 4
	_check("adv2_ops", XGojo.damage_ops(p_out, a).size() == 2 and XGojo.damage_ops(p_in, a).is_empty())
	lg.end_battle(0)


func _six_eyes_infinity() -> void:
	var s := _state()
	var a := _gojo(s)
	var lg := _logic(s)
	var blue := XDB.rec("Skills", XGojo.BLUE)
	var red := XDB.rec("Skills", XGojo.RED)
	_check("first_pays", XGojo.mp_cost(a, blue, 50) == 50)
	_cast(lg, a, XGojo.BLUE)
	_check("same_pays", XGojo.mp_cost(a, blue, 50) == 50)
	_check("alternate_free", XGojo.mp_cost(a, red, 50) == 0)
	_check("max_not_mp", XGojo.mp_cost(a, XDB.rec("Skills", XGojo.RED_MAX), 7) == 7)
	var e: XBattler = lg.enemies[0]
	var hit := {"id": 1, "scope": 1, "damage": {"type": 1}}
	var hp := a.hp
	_check("infinity_blocks", XGojo.infinity_block(lg, e, hit, a) and XGojo.marks(a) == [0, 0])
	XGojo.temp(a).blue = 2
	_check("infinity_once_per_round", not XGojo.infinity_block(lg, e, hit, a) and XGojo.marks(a)[0] == 2)
	lg.end_turn()
	_check("infinity_not_aoe", not XGojo.infinity_block(lg, e, {"id": 1, "scope": 2, "damage": {"type": 1}}, a))
	_check("infinity_next_round", XGojo.infinity_block(lg, e, hit, a) and XGojo.marks(a)[0] == 1)
	XGojo.temp(a).guard_round = -1
	XGojo.temp(a).blue = 1
	var r: Dictionary = lg.apply(e, XDB.rec("Skills", 1), a)
	_check("apply_evaded", bool(r.evaded) and a.hp == hp and XGojo.marks(a)[0] == 0, [r.get("evaded"), a.hp, hp])
	lg.end_battle(0)


func _domain_flash() -> void:
	var s := _state()
	var a := _gojo(s)
	var lg := _logic(s)
	var e: XBattler = lg.enemies[0]
	_check("no_overload_without_domain", not XGojo.overload(lg, e))
	_cast(lg, a, XGojo.DOMAIN)
	var n := 0
	for i in range(200):
		n += 1 if XGojo.overload(lg, e) else 0
	_check("overload_rate", n > 20 and n < 120, n)
	_check("overload_not_actor", not XGojo.overload(lg, a))
	_check("domain_bg_shown", XGojo.domain_shown(lg))
	_check("domain_sure", XGojo.sure(a, XDB.rec("Skills", XGojo.RED)) and not XGojo.sure(a, XDB.rec("Skills", XGojo.STRIKE)))
	a.mp = 0.0
	XGojo.on_black_flash(a)
	_check("flash_mp", is_equal_approx(a.mp, floorf(a.mmp * 0.1)), [a.mp, a.mmp])
	_check("flash_config", not XBlackFlash.config(a).is_empty() and (XBlackFlash.config(a).trigger as Array).has(XGojo.STRIKE))
	a.hp = floorf(a.mhp * 0.2)
	XGojo.after_hit(lg, a)
	var healed := a.hp
	_check("auto_reverse", healed > floorf(a.mhp * 0.2), [healed, a.mhp])
	a.hp = floorf(a.mhp * 0.2)
	XGojo.after_hit(lg, a)
	_check("auto_reverse_once", a.hp == floorf(a.mhp * 0.2))
	lg.end_battle(0)
	XGojo.ENABLED = false
	var t: Array = []
	t.resize(XGojo.ACTOR + 1)
	XGojo.patch_actors(t)
	_check("switch_off", t[XGojo.ACTOR] == null)
	XGojo.ENABLED = true


## 真走 act：花费、加印、伤害都经过整条链
func _real_turns() -> void:
	# 夹具没跑开局，原来就没学难度被动；天启篇改读数值表后结算 ×6，苍一下就打死敌人、后面几招没对象。
	# 这里测的是五条悟的花费与印记，不测难度被动等价（见 xiyou_tianqi_no_diff_passive），照原来不乘
	XTianqiNoDiffPassive.ENABLED = false
	var s := _state()
	var a := _gojo(s)
	var lg := _logic(s)
	var e: XBattler = lg.enemies[0]
	e.hp = e.mhp
	a.mp = a.mmp
	var mp0 := a.mp
	var hp0 := e.hp
	lg.act(a, XDB.rec("Skills", XGojo.BLUE), e)
	_check("act_blue_pays", a.mp < mp0 and XGojo.marks(a) == [1, 0] and e.hp < hp0, [a.mp, mp0, XGojo.marks(a), e.hp, hp0])
	var mp1 := a.mp
	lg.act(a, XDB.rec("Skills", XGojo.RED), e)
	_check("act_red_free", a.mp == mp1 and XGojo.marks(a) == [1, 1], [a.mp, mp1, XGojo.marks(a)])
	var before := e.hp
	if e.is_alive():
		lg.act(a, XDB.rec("Skills", XGojo.PURPLE_OUT), e)
		_check("act_purple", XGojo.marks(a) == [1, 1] and (e.hp < before or e.is_dead()), [XGojo.marks(a), e.hp, before])
	a.hp = floorf(a.mhp * 0.5)
	var hp1 := a.hp
	lg.act(a, XDB.rec("Skills", XGojo.REVERSE), a)
	_check("act_reverse_heals", a.hp > hp1 and XGojo.marks(a)[1] == 2, [a.hp, hp1, a.mhp, XGojo.marks(a)])
	lg.end_battle(0)
	XTianqiNoDiffPassive.ENABLED = true


## T209 R1 P1-1：茈·放只在 XTianqiSkills.rec 套一次卡——底表不改（1 段），D209 split 4＝4 段（gojo_hits 4，每段 18÷4）；
## 期四总开关 PHASE4 开、关都一样 4 段、合计魔攻×18；TUNE_D209 关掉＋reload_table 后回 1 段×11，再开回 4 段（底表没被写脏）
func _purple_segments() -> void:
	var fx := func(r: Dictionary) -> int:
		return ((r.get("yepSeq", {}).get("target", []) as Array).filter(func(c): return str(c[0]).to_lower() == "action effect")).size()
	_check("purple_raw_table_one_seg", fx.call(XDB.table("Skills")[XGojo.PURPLE_OUT]) == 1 and int(XDB.table("Skills")[XGojo.PURPLE_OUT].get("yepEffects", 0)) == 1,
		[fx.call(XDB.table("Skills")[XGojo.PURPLE_OUT]), XDB.table("Skills")[XGojo.PURPLE_OUT].get("yepEffects")])
	var phase0 := XTianqiBase.PHASE4
	var cards0 := XTianqiSkills.CARDS
	XTianqiNoDiffPassive.ENABLED = false
	for p4 in [false, true]:
		XTianqiBase.PHASE4 = p4
		XTianqiSkills.CARDS = false
		XTianqiSkills.reload_table()
		var rec := XDB.rec("Skills", XGojo.PURPLE_OUT)
		_check("purple_seg4_rec_p4_%s" % p4, fx.call(rec) == 4 and int(rec.get("yepEffects", 0)) == 4, [fx.call(rec), rec.get("yepEffects")])
		var s := _state()
		var a := _gojo(s)
		var lg := _logic(s)
		var e: XBattler = lg.enemies[0]
		e.immortal = true  # 四段打完再看（DEATH BREAK 不提前断）
		e.hp = e.mhp
		_cast(lg, a, XGojo.BLUE_MAX)
		_cast(lg, a, XGojo.RED_MAX)
		_cast(lg, a, XGojo.BLUE)
		_cast(lg, a, XGojo.RED)
		a.mp = a.mmp
		var pairs := XGojo.pairs(a)
		XGojo.begin(lg, a, rec)
		var each := XGojo.formula(a, e, rec)
		XGojo.cast = {}
		var logs := lg.act(a, rec, e)
		var hits := logs.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and l.get("target") == e \
			and l.get("skill") is Dictionary and int(l.skill.get("id", 0)) == XGojo.PURPLE_OUT)
		_check("purple_act_4_hits_p4_%s" % p4, pairs == 3 and hits.size() == 4, [pairs, hits.size()])
		_check("purple_total_18_p4_%s" % p4, is_equal_approx(each * hits.size(), a.mat * (9.0 if XTianqiBase.TUNE_D287 else 18.0)), [each, hits.size(), a.mat])  # T496 D287：18 → 9
		# 双 build 时被动「最强」的 note_add <passiveHarmRi:10> 也叠了两遍（damage.gd 逐个扫，伤害 +20%）；单入口后只一个
		var harm := RegEx.create_from_string("(?i)<passiveHarmRi:").search_all(str(XDB.rec("Skills", XGojo.STRONGEST).get("note", ""))).size()
		_check("strongest_harm_once_p4_%s" % p4, harm == 1, harm)
		lg.end_battle(0)
	XTianqiBase.PHASE4 = phase0
	XTianqiSkills.CARDS = cards0
	XTianqiNoDiffPassive.ENABLED = true
	# 回退：TUNE_D209 关掉＋reload_table → 1 段、3 对 ×11；再开回 4 段
	var d209 := XTianqiBase.TUNE_D209
	var d287 := XTianqiBase.TUNE_D287
	var t643 := XTianqiBase.TUNE_T643
	XTianqiBase.TUNE_D209 = false
	XTianqiBase.TUNE_D287 = false  # T496：D287 叠在 D209 后，回退要一起关
	XTianqiBase.TUNE_T643 = false  # T643：叠在 D287 后，回退要一起关
	XTianqiSkills.reload_table()
	var off := XDB.rec("Skills", XGojo.PURPLE_OUT)
	var sp_off := XTianqiSkills.spec(XGojo.PURPLE_OUT)
	_check("purple_d209_off_one_seg", fx.call(off) == 1 and int(off.get("yepEffects", 0)) == 1 and int(sp_off.get("gojo_hits", 1)) == 1 and is_equal_approx(float((sp_off.get("gojo_pairs", []) as Array)[2]), 11.0),
		[fx.call(off), off.get("yepEffects"), sp_off.get("gojo_hits"), sp_off.get("gojo_pairs")])
	XTianqiBase.TUNE_D209 = d209
	XTianqiBase.TUNE_D287 = d287
	XTianqiBase.TUNE_T643 = t643
	XTianqiSkills.reload_table()
	var back := XDB.rec("Skills", XGojo.PURPLE_OUT)
	_check("purple_d209_back_seg4", fx.call(back) == (4 if d209 else 1), fx.call(back))


## 最强之名：证道、36 层骑士战上场的人里有宿傩或甚尔才解锁；证道开放前临时炼狱也算（Kyo 11-14），开放后只认证道；
## 已解锁的真写进全局配置，换存档（XSave 写盘、读档）、证道开放后都不收回
func _unlock() -> void:
	var open0 := XTianqi.ZHENGDAO_OPEN
	XGojo.unlock_override = 0
	XTianqi.ZHENGDAO_OPEN = true  # 证道开放：照原条件
	var s := XTianqi.start_new_game(3, "zhengdao", [1])
	XState.current = s
	XTianqiUnlock.starters = [1, 2, 3]
	_check("unlock_needs_partner", not XGojo.strongest_check(s) and not XGojo.unlocked())
	XTianqiUnlock.starters = [1, 172]
	s.flags.tianqi.difficulty = "lianyu"
	_check("unlock_open_lianyu_no", not XGojo.strongest_check(s) and not XGojo.unlocked())
	s.flags.tianqi.difficulty = "zhengdao"
	_check("unlock_ok", XGojo.strongest_check(s) and XGojo.unlocked())
	_check("unlock_once", not XGojo.strongest_check(s))
	# 证道没开放：炼狱达成即解锁；艰险不算；开关关掉回到只认证道
	XTianqi.ZHENGDAO_OPEN = false
	XGojo.unlock_override = 0
	s.flags.tianqi.difficulty = "jianxian"
	_check("unlock_closed_jianxian_no", not XGojo.strongest_check(s) and not XGojo.unlocked())
	XGojo.BEFORE_ZHENGDAO_LIANYU = false
	s.flags.tianqi.difficulty = "lianyu"
	_check("unlock_switch_off_lianyu_no", not XGojo.strongest_check(s) and not XGojo.unlocked())
	XGojo.BEFORE_ZHENGDAO_LIANYU = true
	XTianqiUnlock.starters = [1, 2]
	_check("unlock_closed_needs_partner", not XGojo.strongest_check(s) and not XGojo.unlocked())
	XTianqiUnlock.starters = [1, 171]
	_check("unlock_closed_lianyu_ok", XGojo.strongest_check(s) and XGojo.unlocked())
	XGojo.unlock_override = 0
	XTianqiUnlock.starters = [171]
	var plain := XState.new()
	XState.current = plain
	_check("unlock_not_outside", not XGojo.strongest_check(plain) and not XGojo.unlocked())
	_unlock_persist()
	XTianqi.ZHENGDAO_OPEN = open0
	XGojo.unlock_override = 1


## 真写盘：炼狱解锁写进测试自己的 options.json，存档写盘；清掉内存、证道开放后读配置、读档，照旧解锁、五条悟不再锁
func _unlock_persist() -> void:
	XSave.dir_override = "user://test_xiyou_gojo_unlock"
	XConfig.path_override = XSave.dir_override.path_join("options.json")
	DirAccess.make_dir_recursive_absolute(XSave.dir_override)
	DirAccess.remove_absolute(XConfig.path_override)
	XConfig._loaded_path = "<unloaded>"
	XGojo.unlock_override = -1
	XTianqi.ZHENGDAO_OPEN = false
	var s := XTianqi.start_new_game(3, "lianyu", [1])
	XState.current = s
	XTianqiUnlock.starters = [1, 172]
	_check("persist.fresh_locked", not XGojo.unlocked() and XGojo.locked(XGojo.ACTOR))
	_check("persist.unlock", XGojo.strongest_check(s) and XGojo.unlocked())
	_check("persist.saved", XSave.save(1))
	XConfig._loaded_path = "<unloaded>"  # 丢掉内存，下一次从盘上读
	XConfig._values = {}
	XState.current = XState.new()
	XTianqi.ZHENGDAO_OPEN = true
	_check("persist.loaded", XSave.load_slot(1))
	_check("persist.kept_after_open", XGojo.unlocked() and not XGojo.locked(XGojo.ACTOR))
	var cfg = JSON.parse_string(FileAccess.get_file_as_string(XConfig.path_override))
	_check("persist.on_disk", cfg is Dictionary and cfg.get(XGojo.UNLOCK_KEY) == true, cfg.get(XGojo.UNLOCK_KEY) if cfg is Dictionary else cfg)
	# 收拾：删测试档、回到内存配置
	if XSave.exists(1):
		DirAccess.remove_absolute(XSave.path(1))
	DirAccess.remove_absolute(XConfig.path_override)
	for f in DirAccess.get_files_at(XSave.dir_override):
		DirAccess.remove_absolute(XSave.dir_override.path_join(f))
	DirAccess.remove_absolute(XSave.dir_override)
	XConfig.path_override = ""
	XSave.dir_override = ""
	XConfig._loaded_path = "<unloaded>"


func _fabao() -> void:
	var s := _state()
	var a: XActor = s.actor(GOJO)
	a.change_level(99)
	s.set_variable(20, 36)
	a.refresh_passive()
	var J := XTianqiJinran
	var mask = J.bound_item(s, GOJO)
	_check("fabao_bound_magic", mask != null and XMagicWeapon.is_magic(mask) and int(XMagicWeapon.level_of(mask)) == 1 and XMagicWeapon.max_level(mask) == 99.0, [XMagicWeapon.level_of(mask), XMagicWeapon.max_level(mask)])
	_check("fabao_grade", XQuality.grade(mask) == 5 and not mask.has("tianqi_affixes"), [XQuality.grade(mask), mask.get("tianqi_affixes")])
	_check("fabao_per_level", XActor.magic_per_level(mask) == [17.0, 19.0, 15.0, 17.0, 32.0, 17.0, 18.0, 15.0], XActor.magic_per_level(mask))
	var hp1 := XActor.magic_param(mask, 0)
	var mat1 := XActor.magic_param(mask, 4)
	_check("fabao_table_hp_mat", hp1 > 0.0 and mat1 > 0.0 and XActor.magic_param(mask, 2) == 0.0, [hp1, XActor.magic_param(mask, 2), mat1])
	# 浸染系数：本命按品阶在原品质百分数上乘倍率（照同档法宝）
	var tier := int(mask[J.FIELD].tier)
	_check("fabao_coef", J.item_coef_pct(mask, 180, s) == J.coef_pct(180, tier), [tier, J.item_coef_pct(mask, 180, s)])
	mask[J.FIELD].tier = J.MAX_TIER
	var mat_top := XActor.magic_param(mask, 4)
	_check("fabao_coef_tier_up", mat_top > mat1, [mat1, mat_top])
	mask[J.FIELD].tier = tier
	# 战斗胜利经验、满级读表
	XMagicWeapon.gain_exp(mask, 50.0, a)
	_check("fabao_exp", int(XMagicWeapon.level_of(mask)) == 1 and XMagicWeapon.exp_of(mask) == 50.0, [XMagicWeapon.level_of(mask), XMagicWeapon.exp_of(mask)])
	var mat_before := a.mat
	XMagicWeapon.gain_exp(mask, 100.0, a)
	_check("fabao_level_up", XMagicWeapon.level_of(mask) > 1.0 and a.mat > mat_before, [XMagicWeapon.level_of(mask), mat_before, a.mat])
	# 喂入：眼罩当目标能吃；当材料仍是本命不能喂
	var junk_id := 0
	for r in XDB.table("Armors"):
		if r is Dictionary and str(r.get("name", "")) != "" and int(r.get("etypeId", 0)) == 3 and XQuality.grade(r) == 0 and not str(r.get("note", "")).contains("req_actors"):
			junk_id = int(r.id)
			break
	s.gain_gear("armor", junk_id, 1)
	var junk: Dictionary = s.gear.back()
	var lv0 := XMagicWeapon.level_of(mask)
	var xp0 := XMagicWeapon.exp_of(mask)
	var fed := XFabaoFeed.feed(s, mask, [junk], a)
	_check("fabao_feed", int(fed.used) == 1 and (XMagicWeapon.level_of(mask) > lv0 or XMagicWeapon.exp_of(mask) > xp0), [junk_id, fed])
	_check("fabao_feed_menu", not XFabaoFeed.actions(s, mask).is_empty())
	# 满盈：没到上限不生效，到了生效
	var lg := _logic(s)
	_check("fabao_manying_low", not XTianqiQilingGuard.at_cap(lg, _unit_of(lg)), XMagicWeapon.level_of(mask))
	mask.level = XMagicWeapon.max_level(mask)
	mask.exp = 7.0
	a.refresh_passive()
	_check("fabao_manying_cap", XTianqiQilingGuard.at_cap(lg, _unit_of(lg)), XMagicWeapon.level_of(mask))
	lg.end_battle(0)
	# 脱下、进出方桌仓库、穿回
	var slot := a.equip_slots().find(XGojo.ARMOR_SLOT_TYPE)
	XEquipment.change(s, a, slot, null)
	XWarehouse.create(s, "<T913:20>")
	XWarehouse.open(s, "<T913>")
	var in_ok := XWarehouse.deposit(s, "armor", mask)
	var stored: Array = XWarehouse.stored(s, "armor")
	var out_ok := not stored.is_empty() and XWarehouse.withdraw(s, "armor", stored[0].rec)
	var back: Array = s.gear.filter(func(e): return str(e.get("kind", "")) == "armor" and int(e.base) == XGojo.ARMOR)
	_check("fabao_warehouse", in_ok and out_ok and back.size() == 1 and XMagicWeapon.level_of(back[0]) == 99.0 and XMagicWeapon.exp_of(back[0]) == 7.0, [in_ok, out_ok, back.size()])
	XEquipment.change(s, a, slot, back[0])
	# 读档两次：等级、经验、浸染词条都在，只有一件
	var jin := _norm(back[0][J.FIELD])
	var seen := []
	for i in range(2):
		XState.current = XState.from_dict(JSON.parse_string(JSON.stringify(XState.current.to_dict())))
		var s2 := XState.current
		var w = J.bound_item(s2, GOJO)
		var all: Array = s2.gear.filter(func(e): return str(e.get("kind", "")) == "armor" and int(e.base) == XGojo.ARMOR)
		for e in s2.actor(GOJO).raw_equip_list():
			if e is Dictionary and str(e.get("kind", "")) == "armor" and int(e.base) == XGojo.ARMOR:
				all.append(e)
		seen.append([all.size(), -1.0 if w == null else XMagicWeapon.level_of(w), -1.0 if w == null else XMagicWeapon.exp_of(w), w != null and _norm(w[J.FIELD]) == jin])
	_check("fabao_reload", seen == [[1, 99.0, 7.0, true], [1, 99.0, 7.0, true]], seen)


static func _norm(v) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(v)), "", true)


func _unit_of(lg: XBattleLogic) -> XActor:
	for x in lg.actors:
		if x is XActor and int(x.actor_id) == GOJO:
			return x
	return null


## 启封可用角色的专属法宝（本命表底本）按运行时数据库（含代码补的、改过备注的）都要有等级和每级属性
func _fabao_all_benming() -> void:
	var bad := []
	var n := 0
	XTianqiPlaceholders.unlock_override = {183: true}  # 里德没开放时查不到六道木剑（T915），这里按开放了查
	for key in XTianqiJinran.data().get("benming", {}):
		if str(key).begins_with("_"):
			continue
		for base in XTianqiJinran.legal_bases(int(key)):
			n += 1
			var r := XDB.rec("Armors", int(base))
			if not XMagicWeapon.is_magic(r) or XMagicWeapon.raw_max_level(r) <= 1.0 or XPower.magic_growth(r).all(func(v): return float(v) == 0.0):
				bad.append([key, base])
	XTianqiPlaceholders.unlock_override = {}
	_check("all_benming_have_level_and_growth", n >= 154 and bad.is_empty(), [n, bad])
