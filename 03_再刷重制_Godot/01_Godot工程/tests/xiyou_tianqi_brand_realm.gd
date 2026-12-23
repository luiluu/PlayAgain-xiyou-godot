extends Node
## 【cc·T514】天启篇七境境底＋境支（XTianqiBrandRealm；T013 3A，养成线 v0.3 第三节第 5 条、烙印 v0.6 第四节第 5 条）：
## 一、表：七行境底、六境 19 支（逆命本线支 hidden，摆出来 18 支）、数是整数；九条带攻境支去攻（任何选法物攻、魔攻倍率都是 1）。
## 二、属性：守一生命 +5%；逆命默认支逐项对；迎劫生命 +8%（D129）。
## 三、换伤支：四条全选 K 那一项 ×1.12；承伤池 铸骨、真形 −10%、四条 +12%、破防 +30% 相加。
## 四、生存：不染减益 10% 不中、砥柱低血受疗 +15%、迎劫大伤三成、逆命每场一次回 20%。
## 五、换支：第一次免费、之后花钱（钱不够不换）、hidden／没立到的不让选；闭关菜单一览、立境后当场选。
## 六、存档：选过的支来回不丢；西游档、开关关着一律没有。

const XIAOYAO := 1
const LVSIJI := 2

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	XTianqiJinran.ENABLED = false  # T839 浸染默认开：队友器灵「挡灾」会替他挡 24%～30%，这里量的是境底本身的数
	XMessageBox.auto = true
	seed(20261125)
	XTianqiBase.clear_cache()
	XTianqiBrand.clear_cache()
	_check("default_on", XTianqiBrandRealm.ENABLED and XTianqiBrandRealm.LINKS_ENABLED and XTianqiBrand.ENABLED, [XTianqiBrandRealm.ENABLED, XTianqiBrandRealm.LINKS_ENABLED, XTianqiBrand.ENABLED])
	_table()
	_params()
	_trade()
	_survive()
	_swap()
	_save()
	_off()
	_links_pools()
	_links_taken_and_dealt()
	_links_amplify_35()
	_links_immortal_team()
	_links_off_and_xiyou()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _state(tianqi := true) -> XState:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return id != LVSIJI)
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


func _setr(a: XActor, realm: int, brand := -1) -> void:
	XZhenqi.data(a)
	a.zhenqi["brand_realm"] = realm
	a.zhenqi["brand"] = XTianqiBrand.node_of(realm) if brand < 0 else brand
	a.zhenqi["brand_carved"] = 1
	a.zhenqi.erase(XTianqiBrandRealm.KEY)


func _pick_all(a: XActor, keys: Dictionary) -> void:
	var bb := {}
	for r in keys:
		bb[str(r)] = str(keys[r])
	XZhenqi.data(a)[XTianqiBrandRealm.KEY] = bb


func _rate_ratio(a: XActor, i: int) -> float:
	var on := a.param_rate(i)
	XTianqiBrandRealm.ENABLED = false
	var off := a.param_rate(i)
	XTianqiBrandRealm.ENABLED = true
	return on / off if off != 0.0 else 0.0


func _table() -> void:
	var d := XTianqiBrandRealm.data()
	var base: Array = d.get("base", [])
	_check("table.base7", base.size() == 7 and base.map(func(b): return str(b.realm)) == XTianqiBrand.data().nodes.realms)
	var total := 0
	var shown := 0
	var ints := true
	for r in range(1, 7):
		total += XTianqiBrandRealm.all_branches(r).size()
		shown += XTianqiBrandRealm.branches(r).size()
	for b in base:
		for k in b.get("params", {}):
			ints = ints and typeof(b.params[k]) in [TYPE_INT, TYPE_FLOAT] and float(b.params[k]) == floorf(float(b.params[k]))
	_check("table.19", total == 19 and shown == 18, [total, shown])
	_check("table.int", ints and int(d.get("branch_pct", 0)) == 3)
	_check("table.no_branch_shouyi", XTianqiBrandRealm.all_branches(0).is_empty())
	# 九条带攻的去攻（D129）：所有支的属性里都没有物攻、魔攻；四条换伤支（D145）
	var atk := 0
	var trade := []
	for r in range(1, 7):
		for b in XTianqiBrandRealm.all_branches(r):
			atk += Array(b.get("params", [])).filter(func(k): return k == "atk" or k == "mat").size()
			if bool(b.get("trade", false)):
				trade.append(str(b.name))
	_check("table.no_atk", atk == 0, atk)
	_check("table.trade4", trade == ["锋骨", "化刃", "劫火", "开印"], trade)


func _params() -> void:
	var s := _state()
	var a: XActor = s.battle_members()[0]
	_setr(a, 0)
	_check("param.shouyi_hp", absf(_rate_ratio(a, 0) - 1.05) < 1e-6, _rate_ratio(a, 0))
	_check("param.shouyi_other", absf(_rate_ratio(a, 2) - 1.0) < 1e-6 and absf(_rate_ratio(a, 5) - 1.0) < 1e-6)
	# 逆命、默认支（每境第一条：涤尘 魔防生命、金骨 物防生命、不移 物防魔防、定形 生命魔防、迎锋 物防生命、逆鳞 生命物防）
	_setr(a, 6)
	var want := {0: 1.0 + (5 + 3 * 4 + 8 + 3 + 3 * 5) / 100.0, 1: 1.05, 2: 1.0, 3: 1.0 + (5 + 3 * 4) / 100.0, 4: 1.0, 5: 1.0 + (5 + 3 * 3) / 100.0, 6: 1.05, 7: 1.05}
	var got := {}
	var ok := true
	for i in 8:
		got[i] = snappedf(XTianqiBrandRealm.param_rate(a, i), 0.0001)
		ok = ok and absf(XTianqiBrandRealm.param_rate(a, i) - float(want[i])) < 1e-6
	_check("param.niming_default", ok, [got, want])
	_check("param.chain", absf(_rate_ratio(a, 0) - float(want[0])) < 1e-6, _rate_ratio(a, 0))
	# 迎劫这一境自己：生命 +8%（3＋D129 的 5），没有物攻魔攻
	_setr(a, 5)
	var r4 := XTianqiBrandRealm.param_rate(a, 0)
	_setr(a, 4)
	_check("param.yingjie_hp8", absf(r4 - XTianqiBrandRealm.param_rate(a, 0) - 0.08 - 0.03) < 1e-6, [r4, XTianqiBrandRealm.param_rate(a, 0)])
	# 穷举所有选法：物攻、魔攻倍率都是 1
	_setr(a, 6)
	var flat := true
	for r in range(1, 7):
		for b in XTianqiBrandRealm.all_branches(r):
			_pick_all(a, {r: b.key})
			flat = flat and XTianqiBrandRealm.param_rate(a, 2) == 1.0 and XTianqiBrandRealm.param_rate(a, 4) == 1.0
	_check("param.no_atk_any_pick", flat)


func _fight(s: XState) -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(1, s)
	return lg


func _trade() -> void:
	var s := _state()
	var lg := _fight(s)
	var a: XActor = lg.actors[0]
	_setr(a, 6)
	var k0 := XTianqiBase.k_for(a, s)
	var t0 := XTianqiBrand.taken_mult(a)
	_check("trade.taken_base", absf(t0 - 0.9) < 1e-6, t0)  # 铸骨 −5%、真形 −5%
	_pick_all(a, {2: "fenggu", 4: "huaren", 5: "jiehuo", 6: "kaiyin"})
	_check("trade.dealt", absf(XTianqiBrandRealm.dealt_mult(a, s) - 1.12) < 1e-6 and absf(XTianqiBase.k_for(a, s) / k0 - 1.12) < 1e-6, [XTianqiBrandRealm.dealt_mult(a, s), XTianqiBase.k_for(a, s) / k0])
	_check("trade.taken", absf(XTianqiBrand.taken_mult(a) - 1.02) < 1e-6, XTianqiBrand.taken_mult(a))
	XTianqiBrand.fight(lg)["guard_break"] = {a: int(lg.turn)}
	_check("trade.with_break_guard", absf(XTianqiBrand.taken_mult(a) - 1.32) < 1e-6, XTianqiBrand.taken_mult(a))  # 同池相加
	XTianqiBrand.fight(lg).erase("guard_break")
	# 只选一条：×1.03；不刻印、停铸骨只能选锋骨（境到 2）
	_setr(a, 2, 4000)
	_pick_all(a, {2: "fenggu"})
	_check("trade.one", absf(XTianqiBrandRealm.dealt_mult(a, s) - 1.03) < 1e-6 and absf(XTianqiBrand.taken_mult(a) - 0.98) < 1e-6, [XTianqiBrandRealm.dealt_mult(a, s), XTianqiBrand.taken_mult(a)])
	lg.end_battle()
	_check("trade.taken_outside", XTianqiBrand.taken_mult(a) == 1.0)


func _harmful() -> int:
	for id in range(2, 60):
		if XSmartAI.harmful_state(id) and not XDB.rec("States", id).is_empty():
			return id
	return -1


func _survive() -> void:
	var s := _state()
	var lg := _fight(s)
	var a: XActor = lg.actors[0]
	var hid := _harmful()
	_setr(a, 0)
	var off := lg.state_rate(a, hid)
	_setr(a, 1)
	_check("buran.state", hid > 0 and absf(XTianqiBrandRealm.state_rate(a, hid) - 0.9) < 1e-6 and absf(lg.state_rate(a, hid) - off * 0.9) < 1e-6, [hid, off, lg.state_rate(a, hid)])
	_check("buran.death_untouched", XTianqiBrandRealm.state_rate(a, 1) == 1.0)
	_check("buran.debuff", absf(XTianqiBrandRealm.debuff_rate(a) - 0.9) < 1e-6)
	# 砥柱：低于一半 +15%，一半以上照常
	_setr(a, 3, 4000)  # 刚立砥柱、烙印 40% 没超过：不吃虚不受补
	a.hp = floorf(a.mhp * 0.4)
	var low := XTianqiBrand.heal(a, 100.0)
	a.hp = floorf(a.mhp * 0.6)
	var high := XTianqiBrand.heal(a, 100.0)
	_check("dizhu.low_heal", low == 115.0 and high == 100.0, [low, high])
	_setr(a, 2)
	a.hp = floorf(a.mhp * 0.4)
	_check("dizhu.not_yet", XTianqiBrand.heal(a, 100.0) == 100.0)
	# 迎劫：0.8 最大生命 → 0.5 ＋ 0.3×0.7 ＝ 0.71；一半以内不动
	_setr(a, 5)
	a.hp = a.mhp
	var m := a.mhp
	var big := XTianqiBrandRealm.big_hit(lg, a, m * 0.8)
	_check("yingjie.big_hit", absf(big - (m * 0.8 - floorf(m * 0.3 * 0.3))) < 1e-6 and XTianqiBrandRealm.big_hit(lg, a, m * 0.5) == m * 0.5, [m, big])
	_setr(a, 4)
	_check("yingjie.not_yet", XTianqiBrandRealm.big_hit(lg, a, m * 0.8) == m * 0.8)
	# 迎劫接在 execute_hp_damage 里（行动外直接调：照 xiyou_boss_output 给一份资源账）
	lg._action_resources = lg._new_lifecycle_resources()
	_setr(a, 5)
	a.hp = a.mhp
	var before := a.hp
	lg.execute_hp_damage(lg.enemies[0], a, floorf(a.mhp * 0.8), false)
	var lost := before - a.hp
	_check("yingjie.real", lost < floorf(a.mhp * 0.8) and lost > floorf(a.mhp * 0.5), [lost, a.mhp])
	# 逆命（核 P1-1 返修）：execute_hp_damage 只记「真掉了血」，这一击结算完 after_hit 才独立回复；
	# 立到逆命的人也立过砥柱，三成以下受疗 +15%：回复量 ＝ floor(floor(mhp×20%)×1.15)
	_setr(a, 6)
	var mhp := a.mhp
	var heal_amt := floorf(floorf(mhp * 0.2) * 1.15)
	a.hp = mhp
	lg.execute_hp_damage(lg.enemies[0], a, floorf(mhp * 0.9), false)
	var hit_hp := a.hp
	_check("niming.deferred", hit_hp < mhp * 0.3, [hit_hp, mhp])  # 伤害里头不回
	XTianqiBrandRealm.after_hit(lg)
	_check("niming.rally", a.hp == hit_hp + heal_amt, [a.hp, hit_hp, heal_amt])
	a.hp = floorf(mhp * 0.5)
	lg.execute_hp_damage(lg.enemies[0], a, floorf(mhp * 0.4), false)
	XTianqiBrandRealm.after_hit(lg)
	_check("niming.once", a.hp < mhp * 0.3, [a.hp, mhp])
	lg.end_battle()
	# 真走 apply：受击结果、弹字还是这一击的正伤害，扣血统计不被回复吃掉，回复另算
	lg = _fight(s)
	a = lg.actors[0]
	_setr(a, 6)
	mhp = a.mhp
	var e: XEnemy = lg.enemies[0]
	var sk: Dictionary = XDB.rec("Skills", 1)
	# 普攻：卡在三成线上 1 点，打中就掉到线下；没打中（闪避、未命中）换一场再来，最多 8 场
	var got := 0.0
	var shown := 0.0
	var hp0 := 0.0
	var r := {}
	for i in 8:
		a.hp = floorf(mhp * 0.3) + 1.0
		hp0 = a.hp
		r = lg.apply(e, sk, a)
		got = float(r.get("hp", 0.0))
		shown = float(r.get("shown", {}).get("hp", 0.0))
		if got > 0.0:
			break
		lg.end_battle()
		lg = _fight(s)
		a = lg.actors[0]
		_setr(a, 6)
		e = lg.enemies[0]
	_check("niming.apply_result_positive", got > 0.0 and shown == got and a.hp == hp0 - got + heal_amt, [got, shown, hp0, a.hp, heal_amt, r.get("missed"), r.get("evaded")])
	lg.end_battle()
	# 四骑士出伤（horseman_strike）同一套：record_hp 是这一下的伤害
	lg = _fight(s)
	a = lg.actors[0]
	_setr(a, 6)
	a.hp = floorf(mhp * 0.6)
	hp0 = a.hp
	var hs := lg.horseman_strike(lg.enemies[0], a, sk, floorf(mhp * 0.5), false)
	_check("niming.horseman", float(hs.record_hp) > 0.0 and float(hs.hp) > 0.0 and a.hp == hp0 - float(hs.hp) + heal_amt, [hs.record_hp, hs.hp, hp0, a.hp])
	lg.end_battle()
	# 残血挨治疗、护盾全挡：不误耗这一次
	lg = _fight(s)
	lg._action_resources = lg._new_lifecycle_resources()
	a = lg.actors[0]
	_setr(a, 6)
	a.hp = floorf(mhp * 0.1)
	lg.execute_hp_damage(lg.actors[1], a, -100.0, false)
	XTianqiBrandRealm.after_hit(lg)
	var after_heal := a.hp
	a.shield = mhp
	lg.execute_hp_damage(e if e != null else lg.enemies[0], a, 100.0, false)
	a.shield = 0.0
	XTianqiBrandRealm.after_hit(lg)
	var after_shield := a.hp
	_check("niming.no_heal_shield_trigger", after_heal < mhp * 0.3 and after_shield == after_heal and not XTianqiBrand.fight(lg).get(XTianqiBrandRealm.RALLY, {}).has(a), [after_heal, after_shield, mhp])
	# 这一次还在：真挨打照常回
	var hp_b := a.hp
	lg.execute_hp_damage(lg.enemies[0], a, 10.0, false)
	XTianqiBrandRealm.after_hit(lg)
	_check("niming.still_available", a.hp > hp_b, [hp_b, a.hp])
	# 不染（核 P2-1）：元素独特效果的灼烧、冰冻在我方受者有效度里也吃 10%；圣佑（增益）不吃
	_setr(a, 0)
	var b0 := XTianqiElementEffects._actor_state_rate(a, XTianqiElementEffects.ST_BURN, 0)
	var f0 := XTianqiElementEffects._actor_state_rate(a, XTianqiElementEffects.ST_FREEZE, 0)
	_setr(a, 1)
	_check("buran.elem_burn_freeze", absf(XTianqiElementEffects._actor_state_rate(a, XTianqiElementEffects.ST_BURN, 0) - b0 * 0.9) < 1e-6
		and absf(XTianqiElementEffects._actor_state_rate(a, XTianqiElementEffects.ST_FREEZE, 0) - f0 * 0.9) < 1e-6
		and absf(XTianqiElementEffects._actor_state_rate(a, XTianqiElementEffects.ST_HOLY, 0) - XTianqiElementEffects._actor_state_rate(a, XTianqiElementEffects.ST_HOLY, 0)) < 1e-6
		and XTianqiBrandRealm.debuff_rate(a) == 0.9, [b0, f0])
	# 抽自己、六亲不认那一下（_plain_hit）换伤支不乘（核 P3-1）
	_setr(a, 6)
	_pick_all(a, {2: "fenggu"})
	XTianqiBrand._plain_hit = a
	var plain := XTianqiBrandRealm.dealt_mult(a, s)
	XTianqiBrand._plain_hit = null
	_check("trade.plain_hit_one", plain == 1.0 and XTianqiBrandRealm.dealt_mult(a, s) > 1.0, plain)
	# 立境当场生效（核 P3-2）
	_setr(a, 1)
	var p0 := a.param(0)
	XTianqiBrand.stand(a)
	_check("stand.param_refresh", XTianqiBrand.realm(a) == 2 and a.param(0) > p0, [p0, a.param(0)])
	lg.end_battle()


func _swap() -> void:
	var s := _state()
	var a: XActor = s.battle_members()[0]
	_setr(a, 3)
	s.gold = 0
	var pre := XTianqiBrandRealm.price(s, a, 2)
	_check("swap.first_free", pre == 0 and XTianqiBrandRealm.choose(s, a, 2, "suihuo") == "" and XTianqiBrandRealm.branch_of(a, 2).key == "suihuo", pre)
	var p := XTianqiBrandRealm.price(s, a, 2)
	_check("swap.price_positive", p > 0, p)
	_check("swap.poor", XTianqiBrandRealm.choose(s, a, 2, "jingu") != "" and XTianqiBrandRealm.branch_of(a, 2).key == "suihuo")
	s.gold = p + 7
	_check("swap.paid", XTianqiBrandRealm.choose(s, a, 2, "jingu") == "" and int(s.gold) == 7 and XTianqiBrandRealm.branch_of(a, 2).key == "jingu", s.gold)
	_check("swap.same_free", XTianqiBrandRealm.choose(s, a, 2, "jingu") == "" and int(s.gold) == 7)
	_check("swap.not_reached", XTianqiBrandRealm.choose(s, a, 4, "dingxing") != "")
	_setr(a, 6)
	_check("swap.hidden", XTianqiBrandRealm.choose(s, a, 6, "benxian") != "" and XTianqiBrandRealm.branches(6).size() == 3)
	# 闭关菜单：人物页有「加深分支」、一览列到立到的段、选完回一览
	var page := XZhenqi.menu(s, {"page": "actor", "id": a.actor_id})
	var labels: Array = page.get("options", []).map(func(o): return str(o.label))
	_check("menu.entry", labels.any(func(l): return l.begins_with("加深分支")), labels)
	var lst := XZhenqi.menu(s, {"page": "branch", "id": a.actor_id})
	_check("menu.list", lst.options.size() == 7, lst.options.size())
	var pk := XZhenqi.menu(s, {"page": "branch_pick", "id": a.actor_id, "r": 1})
	_check("menu.pick", pk.options.size() == 4 and str(pk.lines[1]) == XTianqiBrandRealm.TEXT_COST_FREE, pk)
	var st := XZhenqi.menu(s, {"page": "branch_set", "id": a.actor_id, "r": 1, "k": "qingxin"})
	_check("menu.set", XTianqiBrandRealm.branch_of(a, 1).key == "qingxin" and st.next.page == "branch", st)
	# 打赢心魔：立入下一段后当场到选分支
	_setr(a, 1)
	XZhenqi.trial_done = {"actorId": a.actor_id, "target": 2, "won": true, "brand": true}
	var te := XZhenqi.menu(s, {"page": "trial_end"})
	_check("menu.after_stand", XTianqiBrand.realm(a) == 2 and te.get("next", {}).get("page") == "branch_pick" and int(te.next.r) == 2, te)
	# 核 P1-2：只在方桌大厅换支；不在大厅（塔层、副本）选过的段不让改、不扣钱，没选过的段（破境当场选）照放
	_setr(a, 3)
	_pick_all(a, {1: "dichen"})
	s.gold = 99999999
	var g0 := int(s.gold)
	s.map_id = 30
	var away := XTianqiBrandRealm.choose(s, a, 1, "qingxin")
	var away_pk := XTianqiBrandRealm.pick_page(s, a, 1)
	_check("hall.block_change", away == XTianqiBrandRealm.TEXT_HALL_ONLY and XTianqiBrandRealm.branch_of(a, 1).key == "dichen" and int(s.gold) == g0
		and str(away_pk.lines[1]) == XTianqiBrandRealm.TEXT_HALL_ONLY and away_pk.options.all(func(o): return str(o.next.page) != "branch_set"), [away, away_pk])
	_check("hall.first_pick_ok", XTianqiBrandRealm.choose(s, a, 2, "suihuo") == "" and XTianqiBrandRealm.branch_of(a, 2).key == "suihuo")
	s.map_id = XTianqi.HALL_MAP
	s.set_variable(XDungeon.VAR_INSIDE, 1)
	_check("hall.block_dungeon", XTianqiBrandRealm.choose(s, a, 1, "qingxin") == XTianqiBrandRealm.TEXT_HALL_ONLY and not XTianqiBrandRealm.can_change(s))
	s.set_variable(XDungeon.VAR_INSIDE, 0)
	_check("hall.ok", XTianqiBrandRealm.can_change(s) and XTianqiBrandRealm.choose(s, a, 1, "qingxin") == "" and int(s.gold) < g0)
	# 定稿文字
	_check("text.final", XTianqiBrandRealm.TEXT_MENU == "加深分支（已选 %d/%d）" and XTianqiBrandRealm.describe(XTianqiBrandRealm.branches(1)[0]) == "魔防 +3%、生命 +3%"
		and XTianqiBrandRealm.describe(XTianqiBrandRealm.branches(2)[1]) == "伤害 +3%、承伤 +3%")
	# 不染这一段不显示的西游档
	var ox := _state(false)
	var b: XActor = ox.battle_members()[0]
	_check("menu.xiyou", XTianqiBrandRealm.choose(ox, b, 1, "dichen") != "" and not b.zhenqi.has(XTianqiBrandRealm.KEY))


func _save() -> void:
	var s := _state()
	var a: XActor = s.battle_members()[0]
	_setr(a, 6)
	_pick_all(a, {1: "qingxin", 6: "wentian"})
	var back := XZhenqi.from_save(JSON.parse_string(JSON.stringify(a.zhenqi)))
	_check("save.roundtrip", back.get(XTianqiBrandRealm.KEY) == {"1": "qingxin", "6": "wentian"} and int(back.brand_realm) == 6, back.get(XTianqiBrandRealm.KEY))
	var plain := XZhenqi.from_save({"qi": 5, "realm": 2})
	_check("save.no_new_key", not plain.has(XTianqiBrandRealm.KEY))


func _off() -> void:
	var s := _state()
	var lg := _fight(s)
	var a: XActor = lg.actors[0]
	_setr(a, 6)
	_pick_all(a, {2: "fenggu"})
	XTianqiBrandRealm.ENABLED = false
	var ok := XTianqiBrandRealm.param_rate(a, 0) == 1.0 and XTianqiBrandRealm.dealt_mult(a, s) == 1.0 and XTianqiBrandRealm.taken_add(a) == 0.0 \
		and XTianqiBrandRealm.debuff_rate(a) == 1.0 and XTianqiBrandRealm.big_hit(lg, a, a.mhp * 0.9) == a.mhp * 0.9
	var labels: Array = XZhenqi.menu(s, {"page": "actor", "id": a.actor_id}).get("options", []).map(func(o): return str(o.label))
	_check("off.all_one", ok and not labels.any(func(l): return l.begins_with("加深分支")), labels)
	XTianqiBrandRealm.ENABLED = true
	lg.end_battle()
	# 西游档：同样的数据一律没有
	var x := _state(false)
	var b: XActor = x.battle_members()[0]
	_setr(b, 6)
	_check("off.xiyou", XTianqiBrandRealm.param_rate(b, 0) == 1.0 and XTianqiBrandRealm.dealt_mult(b, x) == 1.0 and XTianqiBrandRealm.taken_add(b) == 0.0)


# ---- T676（T013 3B）18 条标池、7 条已合接线、11 条留接口、被放大线 ≤35%、迎锋＋境底 −16% 进不死队 ----

func _near(a: float, b: float, eps := 1e-4) -> bool:
	return absf(a - b) <= eps


func _affix_entry(key: String, tier: int, grade: String, extra := {}) -> Dictionary:
	return {"key": key, "tier": tier, "grade": grade, "extra": extra}


func _test_skill(id: int, elem_id: int, hit_type: int, formula: String, extra_elems := []) -> Dictionary:
	var sk := {"id": id, "name": "T676_%d" % id, "hitType": hit_type, "stypeId": 1, "scope": 1, "repeats": 1,
		"damage": {"type": 1, "elementId": elem_id, "formula": formula, "variance": 0, "critical": false},
		"effects": [], "note": "", "meta": {}}
	if not extra_elems.is_empty():
		sk["yep"] = {"multipleElements": extra_elems}
	return sk


func _put_equips(a: XActor, list: Array) -> void:
	a.keep_unequippable = true
	for i in range(a.equips.size()):
		a.equips[i] = {}
	for i in range(list.size()):
		if i < a.equips.size():
			a.equips[i] = list[i]
		else:
			a.equips.append(list[i])
	a.read_touch()
	a._pm_base = {}
	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()


func _links_pools() -> void:
	var specs := XTianqiBrandRealm.pool_specs()
	var counts := {"amplify": 0, "dealt": 0, "taken": 0, "utility": 0}
	var all_owned := true
	var all_ints := true
	var keys := []
	for sp in specs:
		var pg := str(sp.get("pool_group", ""))
		if counts.has(pg):
			counts[pg] = int(counts[pg]) + 1
		all_owned = all_owned and str(sp.get("owner", "")) == "brand_branch" and str(sp.get("pool", "")) != "" and str(sp.get("target", "")) != ""
		keys.append(str(sp.get("key", "")))
		var ef: Dictionary = sp.get("effect", {})
		for k in ef:
			var v = ef[k]
			if typeof(v) in [TYPE_INT, TYPE_FLOAT]:
				all_ints = all_ints and float(v) == floorf(float(v))
	_check("t676.pool_18", specs.size() == 18 and counts == {"amplify": 8, "dealt": 1, "taken": 3, "utility": 6}
		and all_owned and all_ints and not keys.has("benxian"), [specs.size(), counts, all_owned, all_ints])
	# 11 条留给 3C/3D/2K 接口在选支与不选支下返回准确整数值
	var s := _state()
	var a: XActor = s.battle_members()[0]
	_setr(a, 6)
	_pick_all(a, {1: "dichen", 2: "fenggu", 3: "huilan", 4: "zhaoxing", 5: "jieyin", 6: "nilin"})
	_check("t676.hook_batch1",
		XTianqiBrandRealm.turn_end_cleanse_pct(a) == 15
		and XTianqiBrandRealm.daofa_benming_amp_pct(a) == 50
		and XTianqiBrandRealm.heal_shield_out_pct(a) == 6
		and XTianqiBrandRealm.alien_affix_amp_pct(a, false) == 20
		and XTianqiBrandRealm.alien_affix_amp_pct(a, true) == 0
		and XTianqiBrandRealm.runeword_num_amp_pct(a) == 50
		and XTianqiBrandRealm.runeword_num_scaled_pct(a, 15) == 22
		and XTianqiBrandRealm.relic_cost_reduce_pct(a) == 30,
		[XTianqiBrandRealm.turn_end_cleanse_pct(a), XTianqiBrandRealm.daofa_benming_amp_pct(a),
		 XTianqiBrandRealm.heal_shield_out_pct(a), XTianqiBrandRealm.alien_affix_amp_pct(a, false),
		 XTianqiBrandRealm.runeword_num_scaled_pct(a, 15), XTianqiBrandRealm.relic_cost_reduce_pct(a)])
	_pick_all(a, {1: "qingxin", 2: "suihuo", 3: "jisha", 4: "dingxing", 5: "yingfeng", 6: "wentian"})
	_check("t676.hook_batch2",
		XTianqiBrandRealm.daofa_choice_count(a, 3) == 5
		and XTianqiBrandRealm.race_rank_bonus(a) == 1
		and XTianqiBrandRealm.race_effective_rank(a, 3, 3) == 4
		and XTianqiBrandRealm.race_effective_rank(a, 7, 7) == 7
		and XTianqiBrandRealm.race_effective_rank(a, 7, 8) == 7
		and XTianqiBrandRealm.race_rank_via_xrace(a) >= 0 and XTianqiBrandRealm.race_rank_via_xrace(a) <= 7
		and XTianqiBrandRealm.skill_cost_pct(a) == -6
		and XTianqiBrandRealm.daofa_all_amp_pct(a) == 30
		and XTianqiBrandRealm.turn_end_cleanse_pct(a) == 0,
		[XTianqiBrandRealm.daofa_choice_count(a, 3), XTianqiBrandRealm.race_effective_rank(a, 3, 3),
		 XTianqiBrandRealm.race_rank_via_xrace(a), XTianqiBrandRealm.skill_cost_pct(a), XTianqiBrandRealm.daofa_all_amp_pct(a)])
	# T716：XRace.effective_rank 接 race_rank_bonus 后，3 阶叠髓火按 4 阶算、7 阶封顶 7 阶、关 LINKS_ENABLED 退回原阶
	var prev_race: Dictionary = (XRace.data(s, a) as Dictionary).duplicate(true)
	s.race.actors[str(a.actor_id)] = {"race": 0, "rank": 3, "free": false, "blood": false, "legacy": []}
	var rk3 := XRace.effective_rank(a, s)
	var via3 := XTianqiBrandRealm.race_rank_via_xrace(a)
	s.race.actors[str(a.actor_id)]["rank"] = 7
	var rk7 := XRace.effective_rank(a, s)
	var via7 := XTianqiBrandRealm.race_rank_via_xrace(a)
	s.race.actors[str(a.actor_id)]["rank"] = 3
	XTianqiBrandRealm.LINKS_ENABLED = false
	var rk3_off := XRace.effective_rank(a, s)
	var via3_off := XTianqiBrandRealm.race_rank_via_xrace(a)
	XTianqiBrandRealm.LINKS_ENABLED = true
	# T716 R1（P2-1 小o 探针）：显式传天启三阶、当前 XState.current 为西游档时髓火仍沿用显式档（4 阶／8%）
	var x_cur := _state(false)
	XState.current = x_cur
	var exp_bonus := XTianqiBrandRealm.race_rank_bonus(a, s)
	var exp_eff := XTianqiBrandRealm.race_effective_rank(a, 3, 7, s)
	var exp_via := XTianqiBrandRealm.race_rank_via_xrace(a, s)
	var exp_xr := XRace.effective_rank(a, s)
	var exp_rate := XRace.rate(s, a)
	XState.current = s
	s.race.actors[str(a.actor_id)] = prev_race
	_check("t716.suihuo_effective_rank",
		rk3 == 4 and via3 == 4 and rk7 == 7 and via7 == 7 and rk3_off == 3 and via3_off == 3,
		[rk3, via3, rk7, via7, rk3_off, via3_off])
	_check("t716.suihuo_explicit_state",
		exp_bonus == 1 and exp_eff == 4 and exp_via == 4 and exp_xr == 4 and _near(exp_rate, 0.08),
		[exp_bonus, exp_eff, exp_via, exp_xr, exp_rate])
	_pick_all(a, {1: "yingyuan"})
	_check("t676.hook_yingyuan", XTianqiBrandRealm.weak_hit_mp_pct(a) == 3 and XTianqiBrandRealm.daofa_choice_count(a, 3) == 3)


func _links_taken_and_dealt() -> void:
	var s := _state()
	var lg := _fight(s)
	var a: XActor = lg.actors[0]
	var foe: XEnemy = lg.enemies[0]
	_setr(a, 6)
	# 1. 迎锋（−6% 对首领／使徒／骑士，叠境底 −10% ＝ −16% → 0.84）
	_pick_all(a, {1: "dichen", 2: "jingu", 3: "huilan", 4: "zhaoxing", 5: "yingfeng", 6: "nilin"})
	foe.horseman = {}
	_check("t676.yingfeng_mob_off", not XTianqiBrandRealm.is_boss_attacker(foe, lg) and _near(XTianqiBrand.taken_mult(a, foe), 0.90), XTianqiBrand.taken_mult(a, foe))
	# 骑士本体
	foe.horseman = {"knight": true, "rec": {"name": "战争骑士", "params": [1000, 100, 100, 100, 100, 100, 100, 100]}}
	_check("t676.yingfeng_knight", XTianqiBrandRealm.is_boss_attacker(foe, lg) and _near(XTianqiBrand.taken_mult(a, foe), 0.84), XTianqiBrand.taken_mult(a, foe))
	# 骑士援军小怪（knight=false、无首领前缀）不触发
	foe.horseman = {"knight": false, "rec": {"name": "战争小兵", "params": [1000, 100, 100, 100, 100, 100, 100, 100]}}
	_check("t676.yingfeng_add_off", not XTianqiBrandRealm.is_boss_attacker(foe, lg) and _near(XTianqiBrand.taken_mult(a, foe), 0.90), XTianqiBrand.taken_mult(a, foe))
	# 守层者（【守层者】前缀）
	foe.horseman = {"knight": false, "rec": {"name": "【守层者】测试首领", "params": [1000, 100, 100, 100, 100, 100, 100, 100]}}
	_check("t676.yingfeng_guardian", XTianqiBrandRealm.is_boss_attacker(foe, lg) and _near(XTianqiBrand.taken_mult(a, foe), 0.84), XTianqiBrand.taken_mult(a, foe))
	# 实走 XDamage.calculate 伤害比 == 0.84 / 0.90
	var sk := _test_skill(99701, 0, 2, "10000")
	var d_on := float(XDamage.calculate(sk, foe, a, {"critical": false, "variance": false, "rawValue": 10000.0}).value)
	XTianqiBrandRealm.LINKS_ENABLED = false
	var d_off := float(XDamage.calculate(sk, foe, a, {"critical": false, "variance": false, "rawValue": 10000.0}).value)
	XTianqiBrandRealm.LINKS_ENABLED = true
	_check("t676.yingfeng_damage_ratio", d_off > 0.0 and _near(d_on / d_off, 0.84 / 0.90, 0.005), [d_on, d_off, d_on / maxf(1.0, d_off)])
	# 2. 定形（−6% 被化形及以上异化怪打；纯守层者不触发定形，侵染/蚀骨不触发，化形/终焉触发）
	_pick_all(a, {4: "dingxing", 5: "jieyin"})
	_check("t676.dingxing_boss_not_alien", not XTianqiBrandRealm.is_huaxing_plus_alien(foe, lg) and _near(XTianqiBrand.taken_mult(a, foe), 0.90))
	lg.set_meta("xwar_alien", {"preset": "normal", "units": {foe: {"tier": "shigu"}}})
	_check("t676.dingxing_shigu_off", not XTianqiBrandRealm.is_huaxing_plus_alien(foe, lg) and _near(XTianqiBrand.taken_mult(a, foe), 0.90))
	lg.set_meta("xwar_alien", {"preset": "normal", "units": {foe: {"tier": "huaxing"}}})
	_check("t676.dingxing_huaxing_on", XTianqiBrandRealm.is_huaxing_plus_alien(foe, lg) and _near(XTianqiBrand.taken_mult(a, foe), 0.84), XTianqiBrand.taken_mult(a, foe))
	lg.remove_meta("xwar_alien")
	foe.horseman = {}
	# 3. 不移（−8% 掩护、嘲讽期间；普通防御不算；is_substitute 算）
	_pick_all(a, {3: "buyi", 4: "zhaoxing", 5: "jieyin"})
	a.guarding = true
	_check("t676.buyi_guard_off", _near(XTianqiBrand.taken_mult(a, foe), 0.90), XTianqiBrand.taken_mult(a, foe))
	a.guarding = false
	_put_equips(a, [{"kind": "armor", "id": 99710, "etypeId": 3, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [{"code": 62, "dataId": 2, "value": 1.0}], "note": "", "meta": {}}])
	_check("t676.buyi_substitute_on", a.is_substitute() and _near(XTianqiBrand.taken_mult(a, foe), 0.82), XTianqiBrand.taken_mult(a, foe))
	_put_equips(a, [])
	# 4. 劫火（HP < 30% 时伤害 +10% 进终伤池 finalAdd，增量记境支；>=30% 为 0）
	_pick_all(a, {5: "jiehuo"})
	a.hp = floorf(a.mhp * 0.30) + 1.0
	_check("t676.jiehuo_above30_off", XTianqiBrandRealm.final_add(a, foe, 1) == 0.0)
	a.hp = floorf(a.mhp * 0.25)
	_check("t676.jiehuo_below30_on", _near(XTianqiBrandRealm.final_add(a, foe, 1), 0.10))
	var r_jh_on := XDamage.calculate(sk, a, foe, {"critical": false, "variance": false, "rawValue": 10000.0})
	XTianqiBrandRealm.LINKS_ENABLED = false
	var r_jh_off := XDamage.calculate(sk, a, foe, {"critical": false, "variance": false, "rawValue": 10000.0})
	XTianqiBrandRealm.LINKS_ENABLED = true
	_check("t676.jiehuo_damage_on", float(r_jh_on.value) > float(r_jh_off.value) and _near(float(r_jh_on.value) / float(r_jh_off.value), 1.10, 0.02),
		[r_jh_on.value, r_jh_off.value])
	lg.end_battle()


func _links_amplify_35() -> void:
	var s := _state()
	var lg := _fight(s)
	var a: XActor = lg.actors[0]
	var ally: XActor = lg.actors[1]
	var foe: XEnemy = lg.enemies[0]
	_setr(a, 6)
	_setr(ally, 6)
	# --- A. 金骨（套装件数 +1，最高 5 件档）：借真实 [2,4,6] 套号 120/164，攻·伤害 5+2（×1.20 → ×1.25）、攻·本系 5+2（×1.26 → ×1.32）均 ≤35% ---
	var orig_tpl := XTianqiSuits.template_table().duplicate(true)
	var tpl_af := orig_tpl.duplicate(true)
	tpl_af["suits"]["120"] = {"kind": "atk_final", "name": "测试攻伤A"}
	tpl_af["suits"]["164"] = {"kind": "atk_final", "name": "测试攻伤B"}
	XTianqiSuits.reload_template(tpl_af)
	# 1 件套不成套，金骨不凭空触发
	_pick_all(a, {2: "jingu"})
	_put_equips(a, [{"kind": "armor", "id": 99720, "etypeId": 3, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "note": "", "meta": {"req_level": "75"}, "equipment": {"suits": [164]}}])
	_check("t676.jingu_1pc_no_fake", _near(XTianqiSuits.attack_mult(a, foe, 0), 1.0), XTianqiSuits.attack_mult(a, foe, 0))
	# 攻·伤害四阶 5+2（120 穿 5 件 + 164 穿 2 件）：关金骨 1.20，开金骨 1.25（≤1.35）
	var eq_af := []
	for i in 5:
		eq_af.append({"kind": "armor", "id": 99721 + i, "etypeId": 3, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "note": "", "meta": {"req_level": "75"}, "equipment": {"suits": [120]}})
	for i in 2:
		eq_af.append({"kind": "armor", "id": 99726 + i, "etypeId": 4, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "note": "", "meta": {"req_level": "75"}, "equipment": {"suits": [164]}})
	_put_equips(a, eq_af)
	var af_jingu := XTianqiSuits.attack_mult(a, foe, 0)
	XTianqiBrandRealm.LINKS_ENABLED = false
	a.param_mark_dirty()
	var af_base := XTianqiSuits.attack_mult(a, foe, 0)
	XTianqiBrandRealm.LINKS_ENABLED = true
	a.param_mark_dirty()
	_check("t676.jingu_atk_final_5p2", _near(af_base, 1.20) and _near(af_jingu, 1.25) and af_jingu <= 1.35, [af_base, af_jingu])
	# 攻·本系四阶 5+2（120 穿 5 件 + 164 穿 2 件，火系 eid=2）：关金骨 1.26，开金骨 1.32（≤1.35）
	var tpl_ae := orig_tpl.duplicate(true)
	tpl_ae["suits"]["120"] = {"kind": "atk_element", "element": "fire", "name": "测试火A"}
	tpl_ae["suits"]["164"] = {"kind": "atk_element", "element": "fire", "name": "测试火B"}
	XTianqiSuits.reload_template(tpl_ae)
	_put_equips(a, eq_af)
	var ae_jingu := XTianqiSuits.attack_mult(a, foe, 2)
	XTianqiBrandRealm.LINKS_ENABLED = false
	a.param_mark_dirty()
	var ae_base := XTianqiSuits.attack_mult(a, foe, 2)
	XTianqiBrandRealm.LINKS_ENABLED = true
	a.param_mark_dirty()
	_check("t676.jingu_atk_elem_5p2", _near(ae_base, 1.26) and _near(ae_jingu, 1.32) and ae_jingu <= 1.35, [ae_base, ae_jingu])
	XTianqiSuits.reload_template({})
	# --- B. 化刃（宝珠高一阶，五阶不再升）：3 颗 4 阶火珠 24% → 30%（≤35%）；5 阶仍 30%；队友不受影响 ---
	var cfg := XOrbs.config()
	var fire_fam := {}
	for fam in cfg.get("families", []):
		for ln in fam.get("lines", []):
			if str(ln[0]).to_upper().strip_edges() == "ELEMENT AMPLIFY 2":
				fire_fam = fam
				break
		if not fire_fam.is_empty():
			break
	var orb4_id := int(fire_fam.ids[3])
	var orb5_id := int(fire_fam.ids[4])
	var mk_orb_eq := func(base_id: int, orb_id: int) -> Dictionary:
		return {"kind": "weapon", "id": base_id, "etypeId": 1, "params": [0, 0, 100, 0, 100, 0, 0, 0],
			"traits": [], "note": "", "meta": {}, "yep": {}, "augmentSlots": ["武器宝珠"], "augmentSlotItems": ["item %d" % orb_id]}
	_pick_all(a, {4: "huaren"})
	_pick_all(ally, {4: "dingxing"})
	_put_equips(a, [mk_orb_eq.call(99741, orb4_id), mk_orb_eq.call(99742, orb4_id), mk_orb_eq.call(99743, orb4_id)])
	_put_equips(ally, [mk_orb_eq.call(99744, orb4_id), mk_orb_eq.call(99745, orb4_id), mk_orb_eq.call(99746, orb4_id)])
	var sum_amp := func(vlist: Array) -> float:
		var tot := 0.0
		for v in vlist:
			tot += float(v.get("_tq_orb_amp", {}).get("2", 0.0))
		return tot
	var orb4_on: float = sum_amp.call(XTianqiOrbs.views(a.equip_list()))
	var ally_orb4: float = sum_amp.call(XTianqiOrbs.views(ally.equip_list()))
	XTianqiBrandRealm.LINKS_ENABLED = false
	var orb4_off: float = sum_amp.call(XTianqiOrbs.views(a.equip_list()))
	XTianqiBrandRealm.LINKS_ENABLED = true
	_put_equips(a, [mk_orb_eq.call(99747, orb5_id), mk_orb_eq.call(99748, orb5_id), mk_orb_eq.call(99749, orb5_id)])
	var orb5_on: float = sum_amp.call(XTianqiOrbs.views(a.equip_list()))
	_check("t676.huaren_orbs", _near(orb4_off, 0.24) and _near(orb4_on, 0.30) and _near(ally_orb4, 0.24) and _near(orb5_on, 0.30) and orb5_on <= 0.35,
		[orb4_off, orb4_on, ally_orb4, orb5_on])
	# --- C. 开印（七印套装 2 件档 ×1.5）：7 套全部整数放大且 ≤35%，3 件档不动，xun param_rate 生效 ---
	_pick_all(a, {6: "kaiyin"})
	var expect2 := {"bai": 30, "hong": 22, "hei": -22, "hui": 22, "xun": 22, "zhen": 22, "mo": 30}
	var qiyin_ok := true
	var qiyin_max := 0
	for seal in expect2:
		var eq_q := [
			{"kind": "armor", "id": 99750, "etypeId": 3, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "note": "", "meta": {}, "qiyin": {"kind": "set", "seal": seal, "part": "head"}},
			{"kind": "armor", "id": 99751, "etypeId": 4, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "note": "", "meta": {}, "qiyin": {"kind": "set", "seal": seal, "part": "body"}},
		]
		_put_equips(a, eq_q)
		var fxs := XTianqiQiyinEffects.gear_effects(a)
		var got_v := int(fxs[0].get("value", 0)) if not fxs.is_empty() else 999
		qiyin_ok = qiyin_ok and got_v == int(expect2[seal])
		qiyin_max = maxi(qiyin_max, absi(got_v))
		if seal == "hui":
			qiyin_ok = qiyin_ok and int(fxs[0].get("below_pct", 0)) == 50  # 条件阈值不被缩放
		if seal == "xun":
			qiyin_ok = qiyin_ok and _near(XTianqiQiyinEffects.param_rate(a, 0), 1.22)
	# 金骨不放大七印件数（2 件七印不会出 3 件档）
	_pick_all(a, {2: "jingu", 6: "nilin"})
	_put_equips(a, [
		{"kind": "armor", "id": 99752, "etypeId": 3, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "note": "", "meta": {}, "qiyin": {"kind": "set", "seal": "xun", "part": "head"}},
		{"kind": "armor", "id": 99753, "etypeId": 4, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "note": "", "meta": {}, "qiyin": {"kind": "set", "seal": "xun", "part": "body"}},
	])
	var xun_fxs := XTianqiQiyinEffects.gear_effects(a)
	var no_3pc := xun_fxs.all(func(fx): return not str(fx.get("src", "")).ends_with(":3"))
	_check("t676.kaiyin_all7_and_le35", qiyin_ok and qiyin_max <= 35 and no_3pc, [qiyin_ok, qiyin_max, no_3pc])
	print("T676_AMP_CAP|suit_af=%.2f%%|suit_ae=%.2f%%|orb_elem=%.2f%%|qiyin2_max=%d%%|rw_num_15to=%d%%" % [
		(af_jingu - 1.0) * 100.0, (ae_jingu - 1.0) * 100.0, orb5_on * 100.0, qiyin_max, XTianqiBrandRealm.scale_int_pct(15, 50)])
	_put_equips(a, [])
	_put_equips(ally, [])
	lg.end_battle()


func _links_immortal_team() -> void:
	# 搭配 1 不死队（预算稿 v0.16 五.1＋附表一 3B）：8 部位 4 阶极品减伤+火抗+生命、守套 5 件、心之钢、队友庇护光环 + 真气逆命境底 −10% + 迎锋 −6% = −16%（0.84）
	var s := _state()
	var lg := _fight(s)
	var a: XActor = lg.actors[0]
	var ally: XActor = lg.actors[1]
	var foe: XEnemy = lg.enemies[0]
	a.change_level(80)
	_setr(a, 6)
	_pick_all(a, {1: "dichen", 2: "jingu", 3: "huilan", 4: "zhaoxing", 5: "yingfeng", 6: "nilin"})
	foe.horseman = {"knight": false, "rec": {"name": "【守层者】不死队靶首领", "params": [100000, 1000, 1000, 1000, 1000, 1000, 100, 100]}}
	var orig_tpl := XTianqiSuits.template_table().duplicate(true)
	var test_tpl := orig_tpl.duplicate(true)
	test_tpl["suits"]["120"] = {"kind": "def_reduce", "name": "守套5"}
	XTianqiSuits.reload_template(test_tpl)
	_put_equips(a, [])
	var bare_f := a.element_rate(2)
	var bare_i := a.element_rate(3)
	var items := []
	for i in 8:
		var it := {"kind": "armor", "id": 99760 + i, "etypeId": 3, "params": [0, 0, 0, 0, 0, 0, 0, 0],
			"traits": [{"code": 11, "dataId": 2, "value": 0.70}] if i == 0 else [],
			"note": "", "meta": {"req_level": "75"},
			"tianqi_affixes": [
				_affix_entry("damage_reduction", 4, "perfect"),
				_affix_entry("element_resist", 4, "perfect", {"element": "fire"}),
				_affix_entry("mhp", 4, "perfect"),
			]}
		if i < 5:
			it["equipment"] = {"suits": [120]}
		items.append(it)
	items.append(XActor.make_equip("armor", XHeartsteel.ARMOR))
	_put_equips(a, items)
	_put_equips(ally, [{"kind": "armor", "id": 99770, "etypeId": 9, "params": [0, 0, 0, 0, 0, 0, 0, 0],
		"traits": [], "note": "", "meta": {}, "tianqi_affixes": [_affix_entry("aura_shelter", 4, "perfect")]}])
	XTianqiAffixBattle.start(lg)
	a.hp = a.mhp
	var sk_none := _test_skill(99781, 0, 2, "10000")
	var sk_fire := _test_skill(99782, 2, 2, "10000")
	var sk_dual := _test_skill(99783, 2, 2, "10000", [3])
	var sk_sure := _test_skill(99784, 0, 0, "10000")
	var tp := XTianqiBrandRealm.taken_parts(a, foe, lg)
	var r_none := XDamage.calculate(sk_none, foe, a, {"critical": false, "variance": false, "rawValue": 10000.0})
	var r_fire := XDamage.calculate(sk_fire, foe, a, {"critical": false, "variance": false, "rawValue": 10000.0})
	var r_dual := XDamage.calculate(sk_dual, foe, a, {"critical": false, "variance": false, "rawValue": 10000.0})
	var r_sure := XDamage.calculate(sk_sure, foe, a, {"critical": false, "variance": false, "rawValue": 10000.0})
	# 无属性：词条 0.75 × 守套 0.85 × 庇护 0.94 × (境底 −10% ＋ 迎锋 −6% ＝ 0.84) ＝ 0.50337
	# 火对口（T693 / Kyo 12-04 事项 98 拍 T536 拍板卡甲）：装备固定火抗 0.70 × 自带 bare_f 相乘再 × 随机词条 0.60（同 xiyou_t530_ledger_core.gd:607）
	var m_base := 0.75 * 0.85 * 0.94
	var m_realm := 0.84
	var want_fire := m_base * m_realm * bare_f * 0.70 * 0.60
	var net_none := float(r_none.breakdown.row.incoming) * XTianqiBrand.taken_mult(a, foe)
	var net_fire := net_none * float(r_fire.breakdown.row.resistance)
	var net_dual := net_none * float(r_dual.breakdown.row.resistance)
	var net_sure := float(r_sure.breakdown.row.incoming) * XTianqiBrand.taken_mult(a, foe)
	# 对比关闭 3B 迎锋（仅境底 −10% = 0.90）：实打伤害严格按 0.84 / 0.90
	XTianqiBrandRealm.LINKS_ENABLED = false
	var r_none_3a := XDamage.calculate(sk_none, foe, a, {"critical": false, "variance": false, "rawValue": 10000.0})
	XTianqiBrandRealm.LINKS_ENABLED = true
	# 迎劫大招（超最大生命一半部分再少受 30%）
	var big_out := XTianqiBrandRealm.big_hit(lg, a, a.mhp * 0.8)
	var big_want := a.mhp * 0.8 - floorf(a.mhp * 0.3 * 0.3)
	print("T676_IMMORTAL|realm_taken=%.2f%%(base=%.2f%%+yf=%.2f%%)|none_net=%.4f|fire_net=%.4f|dual_net=%.4f|sure_net=%.4f|dmg_on=%.0f|dmg_3a=%.0f|ratio=%.4f" % [
		tp.total * 100.0, tp.base * 100.0, tp.yingfeng * 100.0, net_none, net_fire, net_dual, net_sure,
		float(r_none.value), float(r_none_3a.value), float(r_none.value) / maxf(1.0, float(r_none_3a.value))])
	_check("t676.immortal_team_16pct",
		_near(tp.base, -0.10) and _near(tp.yingfeng, -0.06) and _near(tp.total, -0.16)
		and _near(net_none, m_base * m_realm)
		and _near(net_fire, want_fire)
		and _near(float(r_dual.breakdown.row.resistance), bare_i)
		and _near(net_sure, m_base * m_realm)
		and _near(float(r_none.value) / float(r_none_3a.value), 0.84 / 0.90, 0.005)
		and _near(big_out, big_want, 1.0),
		{"tp": tp, "net_none": net_none, "want": m_base * m_realm, "net_fire": net_fire, "want_fire": want_fire, "bare_f": bare_f, "ratio": float(r_none.value) / maxf(1.0, float(r_none_3a.value))})
	XTianqiSuits.reload_template({})
	_put_equips(a, [])
	_put_equips(ally, [])
	lg.end_battle()


func _links_off_and_xiyou() -> void:
	# 1. 天启篇 LINKS_ENABLED=false：退回 3A（境底 −10%＋2 条换伤支 +6% ＝ −4% 仍在，3B 全部 18 条联动归零）
	var s := _state()
	var lg := _fight(s)
	var a: XActor = lg.actors[0]
	var foe: XEnemy = lg.enemies[0]
	_setr(a, 6)
	_pick_all(a, {1: "dichen", 2: "jingu", 3: "buyi", 4: "huaren", 5: "yingfeng", 6: "kaiyin"})
	foe.horseman = {"knight": true, "rec": {"name": "【骑士】测试", "params": [1000, 100, 100, 100, 100, 100, 100, 100]}}
	a.hp = floorf(a.mhp * 0.2)
	XTianqiBrandRealm.LINKS_ENABLED = false
	var off_ok := _near(XTianqiBrandRealm.taken_add(a, foe, lg), -0.04) \
		and XTianqiBrandRealm.final_add(a, foe, 1) == 0.0 \
		and XTianqiBrandRealm.suit_piece_bonus(a) == 0 \
		and XTianqiBrandRealm.orb_rank_bonus(a) == 0 \
		and XTianqiBrandRealm.qiyin_set2_amp_pct(a) == 0 \
		and XTianqiBrandRealm.daofa_benming_amp_pct(a) == 0 \
		and XTianqiBrandRealm.runeword_num_amp_pct(a) == 0 \
		and XTianqiBrandRealm.race_rank_bonus(a) == 0 \
		and XTianqiBrandRealm.turn_end_cleanse_pct(a) == 0
	XTianqiBrandRealm.LINKS_ENABLED = true
	_check("t676.links_off_fallback_3a", off_ok)
	lg.end_battle()
	# 2. 西游档零改动：所有 3B 接口与联动全归零
	var x := _state(false)
	var b: XActor = x.battle_members()[0]
	_setr(b, 6)
	_pick_all(b, {1: "dichen", 2: "jingu", 3: "buyi", 4: "huaren", 5: "jiehuo", 6: "kaiyin"})
	b.hp = floorf(b.mhp * 0.2)
	var xiyou_ok := not XTianqiBrandRealm.links_on(x) \
		and XTianqiBrandRealm.taken_add(b) == 0.0 \
		and XTianqiBrandRealm.final_add(b, foe, 1) == 0.0 \
		and XTianqiBrandRealm.suit_piece_bonus(b) == 0 \
		and XTianqiBrandRealm.orb_rank_bonus(b) == 0 \
		and XTianqiBrandRealm.qiyin_set2_amp_pct(b) == 0 \
		and XTianqiBrandRealm.daofa_benming_amp_pct(b) == 0 \
		and XTianqiBrandRealm.daofa_all_amp_pct(b) == 0 \
		and XTianqiBrandRealm.daofa_choice_count(b, 3) == 3 \
		and XTianqiBrandRealm.race_rank_bonus(b) == 0 \
		and XTianqiBrandRealm.race_rank_via_xrace(b) == 0 \
		and XTianqiBrandRealm.alien_affix_amp_pct(b, false) == 0 \
		and XTianqiBrandRealm.runeword_num_amp_pct(b) == 0 \
		and XTianqiBrandRealm.turn_end_cleanse_pct(b) == 0 \
		and XTianqiBrandRealm.weak_hit_mp_pct(b) == 0 \
		and XTianqiBrandRealm.heal_shield_out_pct(b) == 0 \
		and XTianqiBrandRealm.skill_cost_pct(b) == 0 \
		and XTianqiBrandRealm.relic_cost_reduce_pct(b) == 0
	_check("t676.xiyou_zero_change", xiyou_ok)
