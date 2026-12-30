extends "res://tests/xiyou_t977_attack_speed.gd"
## T978（D558、D563）：战技回响／魔法回响的归类、来源、一次一掷不连锁；吸血每段效率的手算例；红印只管普攻；冥羽 2／3 段；装备池取高。

const LS := {"key": "lifesteal", "tier": 4, "grade": "perfect", "extra": {}}


## 固定掷骰结果、数回响掷了几次
class Dice extends XBattleLogic:
	var echo_roll := 0.0
	var rolls := 0
	func _float(reason: String) -> float:
		var v := super(reason)
		if reason == "tianqi_affix_recast":
			rolls += 1
			return echo_roll
		return v


func _run() -> void:
	XTianqiSkillLevel.ENABLED = false
	XTianqiSkillAffix.ENABLED = false
	XTianqiSkillPeak.ENABLED = false
	XTianqiAttackLine.LEVEL = false
	XTianqiJinran.ENABLED = false  # 入队随机带的器灵会回 TP、回血，不定种子
	XMessageBox.auto = true
	XTianqiBalance.data()["combat_rules"]["enemy_hp_pct"] = 100
	var only: Array = Array(OS.get_cmdline_user_args()).filter(func(x): return x.begins_with("--only=")).map(func(x): return x.substr(7))
	for f in [_kinds_of, _echo_sources, _echo_cast, _roll_variant, _steal_cases, _steal_merge, _red_skill, _feather, _feather_myth, _best_gear, _bone_hands, _swap_gear, _xiangyun, _domain]:
		if only.is_empty() or only[0].split(",").has(f.get_method()):
			f.call()
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		print("%s:%s -> %s" % ["PASS" if x.passed else "FAIL", x.name, str(x.detail).left(300)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


func _actor() -> XActor:
	var id: int = _weak()[0]
	XState.current = _state(id)
	return XState.current.actor(id)


# ---- 回响 ----

func _kinds_of() -> void:
	_actor()
	# 天剑、水淹七军（魔法类型但按物理结算）战技；投球术、豹魂之力（必中、卡面只吃魔攻）魔法；治疗、打自己人的没有
	for c in [[311, "zhan"], [686, "zhan"], [103, "mo"], [5135, "mo"], [10123, "mo"], [4442, ""]]:
		_check("kind.%d" % c[0], XTianqiEcho.kind_of(XDB.rec("Skills", c[0])) == c[1], [XDB.rec("Skills", c[0]).name, XTianqiEcho.kind_of(XDB.rec("Skills", c[0]))])
	# 控制招、公式为 0 的（治疗大招、公共事件合击）不回响；带球灌篮只吃魔攻，归魔法
	for c in [[5514, ""], [10292, ""], [543, ""], [162, "mo"]]:
		_check("kind.%d" % c[0], XTianqiEcho.kind_of(XDB.rec("Skills", c[0])) == c[1], XTianqiEcho.kind_of(XDB.rec("Skills", c[0])))
	# 说明里写「召唤」的普通伤害招能回响，真变身的不能
	var a0 := _actor()
	for c in [[1094, true], [160, true], [102, true], [315, true], [10146, false]]:
		_check("recast_ok.%d" % c[0], XTianqiAffixBattle.can_recast_skill(null, a0, XDB.rec("Skills", c[0])) == c[1], c)
	# 每一招改写过的伤害招都归得进一种，混合的也只归一种
	var n := {"zhan": 0, "mo": 0}
	var bad := []
	for k in XTianqiSkills.data().skills:
		var sk := XDB.rec("Skills", int(k))
		if sk.is_empty() or not int(sk.damage.type) in [1, 5] or int(sk.scope) >= 7 or int(k) in [5514, 10292, 543]:
			continue
		var kind := XTianqiEcho.kind_of(sk)
		if n.has(kind):
			n[kind] += 1
		else:
			bad.append(k)
	_check("kind.all", bad.is_empty() and n.zhan > 100 and n.mo > 100, [n, bad])


func _echo_sources() -> void:
	_actor()
	var got := {}
	for key in XTianqiSkills.again_sources():
		var rec: Dictionary = XDB.rec("Skills", key) if key is int else XTianqiSkills.gear_view(XGear.template(str(key).get_slice(":", 0), int(str(key).get_slice(":", 1))))
		got[str(key)] = [XBattleLogic.again_in(rec.get("meta", {}), {"stypeId": 1}), XBattleLogic.again_in(rec.get("meta", {}), {"stypeId": 2})]
	# 方案 A 表：狼堡科技十级、梦寻秘境、奔走之友两种都有；逆天难、魂海刻度、龙虎天师只有魔法
	var want := {"5162": [0, 5], "5506": [5, 5], "10137": [0, 5], "8039": [0, 5], "armor:4110": [5, 5], "4924": [10, 0]}
	for i in 10:
		want[str(4588 + i)] = [i / 2 + 1, i / 2 + 1]
	_check("echo.sources", got == want, got)
	_check("echo.4892_off", XBattleLogic.again_in(XDB.rec("Skills", 4892).get("meta", {}), {"stypeId": 1}) == 0, XDB.rec("Skills", 4892).get("meta", {}).get("AgainUseAll"))


## 出一次 id 这招；ranks＝[战技词条条数, 魔法词条条数]，roll＝这一掷
func _cast(id: int, zhan: int, mo: int, roll: float, extra_skill := 0) -> Dictionary:
	var a := _actor()
	var s: XState = XState.current
	var list := []
	for i in zhan:
		list.append({"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}})
	for i in mo:
		list.append({"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}})
	_dress(s, a, "dunfeng", [], 4, list)
	if extra_skill > 0:
		a.learn_skill(extra_skill)
		a.refresh_passive()
	var lg := Dice.new()
	lg.echo_roll = roll
	lg.setup(_troop, s, XBattleRandom.create(XRandomStream.hex64(7)))
	for e in lg.enemies:
		e.add_param(0, 1e12)
		e.param_mark_dirty()
		e.recover_all()
		e.hp = e.mhp
	lg.turn = 1
	XAlienBattle.start(lg)
	a.recover_all()
	a.tp = a.max_tp()
	var logs := lg.act(a, XDB.rec("Skills", id), lg.enemies[0])
	var out := {"echoes": logs.filter(func(x): return x is Dictionary and bool(x.get("recast", false))).size(), "rolls": lg.rolls, "zhan": XTianqiEcho.chance(a, "zhan"), "mo": XTianqiEcho.chance(a, "mo"), "hits": _hits(lg, a, logs, id).size()}
	if extra_skill > 0:
		a.forget_skill(extra_skill)
		a.refresh_passive()
	return out


func _echo_cast() -> void:
	var plain := _cast(311, 0, 0, 0.0)
	_check("echo.none_no_roll", plain.echoes == 0 and plain.rolls == 0, plain)
	var one := _cast(311, 1, 0, 0.1)
	_check("echo.zhan_once", one.echoes == 1 and one.rolls == 1 and one.hits == plain.hits * 2 and one.zhan == 15.0 and one.mo == 0.0, one)
	_check("echo.wrong_kind", _cast(311, 0, 2, 0.0).rolls == 0 and _cast(103, 2, 0, 0.0).rolls == 0)
	_check("echo.mo", _cast(103, 0, 1, 0.1).echoes == 1)
	# 两条词条＋梦寻秘境：相加成 35%，仍只掷一次、只多放一遍
	var sum := _cast(311, 2, 0, 0.349, 5506)
	var miss := _cast(311, 2, 0, 0.351, 5506)
	_check("echo.sum_one_roll", sum.zhan == 35.0 and sum.rolls == 1 and sum.echoes == 1 and miss.rolls == 1 and miss.echoes == 0, [sum, miss])


func _roll_variant() -> void:
	var a := _actor()
	var n := {"zhan": 0, "mo": 0}
	seed(978)
	for i in 400:
		var e := XTianqiAffixRoll._entry("recast", 4, "shenhua", func(): return randf())
		n[str(e.extra.variant)] += 1
	_check("affix.two_kinds", n.zhan > 150 and n.mo > 150, n)
	_check("affix.still_banned", XTianqiAffixTable.is_action_rare("recast") and is_equal_approx(float(XTianqiAffixTable.affix("recast").weight), 0.04) and a != null)


# ---- 吸血手算 ----

## 每段都打满上限时，这一手回了最大生命的百分之几
func _heal_pct(attack: bool, segs: int, foes: int, speed := 100, echo := false) -> float:
	var a := _actor()
	var s: XState = XState.current
	var list := [LS]
	if echo:
		list.append({"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}})
	if speed >= 200:
		list.append(COMBO)
	L._d()["lianji_pct"] = maxi(1, speed - (200 if speed >= 200 else 100))
	_dress(s, a, "dunfeng", ["lianji"] if speed > 100 else [], 4, list)
	var lg := Dice.new()
	lg.setup(_troop, s, XBattleRandom.create(XRandomStream.hex64(5)))
	while lg.enemies.size() < 5:
		lg.enemies.append(XEnemy.new().setup(int(lg.enemies[0].enemy_id), 0, 100.0))
	for i in lg.enemies.size():
		var e: XEnemy = lg.enemies[i]
		e.add_param(0, 1e15)
		e.param_mark_dirty()
		e.recover_all()
		e.hp = e.mhp if i < foes else 0.0
		if i >= foes and not e.state_ids.has(1):
			e.state_ids.append(1)
	lg.turn = 1
	XAlienBattle.start(lg)
	a.recover_all()
	a.add_param(2, 1e9)
	a.param_mark_dirty()
	a.param_refresh()
	if attack and foes > 1:
		L._d()["lianji_pct"] = speed - 200
	var sk := _flat(a, segs) if attack else _skill(segs, 2 if foes > 1 or segs == 12 else 1)
	if attack and foes > 1:
		sk.scope = 2
	a.hp = 1.0
	lg.act(a, sk, lg.enemies[0])
	var pct := (a.hp - 1.0) / a.mhp * 100.0
	a.add_param(2, -1e9)
	L._d()["lianji_pct"] = 100
	return snappedf(pct, 0.01)


func _skill(segs: int, scope: int) -> Dictionary:
	var sk := XDB.rec("Skills", 311).duplicate(true)
	sk.erase("yepSeq")
	sk.repeats = segs
	sk.scope = scope
	sk.damage.variance = 0
	sk.damage.critical = false
	sk.hitType = 1
	sk.successRate = 1000
	return sk


func _steal_cases() -> void:
	# [名字, 普攻, 段数, 敌人数, 攻速, 回响, 应回最大生命%]
	for c in [["skill_1", false, 1, 1, 100, false, 10.0], ["skill_3", false, 3, 1, 100, false, 15.0], ["chen_16", false, 16, 1, 100, false, 47.5],
			["aoe12_1", false, 12, 1, 100, false, 12.5], ["aoe12_3", false, 12, 3, 100, false, 37.5], ["aoe12_4", false, 12, 4, 100, false, 50.0],
			["attack_300", true, 1, 1, 300, false, 30.0], ["fukong_5x250", true, 5, 1, 250, false, 50.0], ["attack_3_240", true, 3, 1, 240, false, 36.0],
			["echo_1", false, 1, 1, 100, true, 12.5],
			["aoe_attack_1x300_5", true, 1, 5, 300, false, 20.0], ["aoe_attack_3x400_5", true, 3, 5, 400, false, 60.0]]:
		var v := _heal_pct(c[1], c[2], c[3], c[4], c[5])
		_check("steal." + c[0], absf(v - float(c[6])) < 0.05, [v, c[6]])


## 名刀饮血＋词条吸血合占一份上限；反击那一下按 25%；没到上限时按伤害×效率
func _steal_merge() -> void:
	var a := _actor()
	var s: XState = XState.current
	var base := 0.0  # 对照：同一把刀不带吸取时这一手自己回的（掷到的别的词条）
	for both in [null, false, true]:
		_dress(s, a, "", [], 0)  # 不带境界：砥柱境底低于半血时受疗 +15%
		a.equips[0] = XGear.create("weapon", 466, s)
		XTianqiAffixRoll.set_affixes(a.equips[0], [LS] if both == true else [])
		a.refresh_passive()
		a.param_mark_dirty()
		a.read_touch()
		var lg := _fight(s, 83)
		a.add_param(2, 1e9)
		a.param_mark_dirty()
		a.param_refresh()
		a.hp = floorf(a.mhp * 0.5)
		var from := a.hp
		var sk := _flat(a)
		if both == null:
			sk["lifeSteal"] = {}
		var n := _hits(lg, a, lg.act(a, sk, lg.enemies[0]), 344).size()
		var pct := (a.hp - from) / a.mhp * 100.0
		a.add_param(2, -1e9)
		if both == null:
			base = pct
			continue
		pct -= base
		_check("steal.w466_%s" % ("with_affix" if both else "alone"), int(sk.id) == 344 and absf(pct - (10.0 + 2.5 * (n - 1))) < 0.05, [n, pct])
	_dress(s, a, "dunfeng", [], 4, [LS])
	var lg2 := _fight(s, 84)
	var sk2 := _skill(1, 1)
	XTianqiAffixBattle.begin_action(lg2, a, sk2)
	var got := []
	for depth in [0, 1]:
		XTianqiSkills.counter_depth = depth
		lg2._steal_seg = {}
		a.hp = 1.0
		XTianqiAffixBattle.after_apply(lg2, a, sk2, lg2.enemies[0], {"hp": 1e12, "missed": false, "evaded": false})
		got.append(snappedf((a.hp - 1.0) / a.mhp * 100.0, 0.01))
	XTianqiSkills.counter_depth = 0
	lg2._steal_seg = {}
	_check("steal.counter_quarter", absf(got[0] - 10.0) < 0.01 and absf(got[1] - 2.5) < 0.01, got)


# ---- 红印、冥羽、装备池 ----

func _red_weapon() -> Dictionary:
	var red := {"kind": "weapon", "name": "t", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 1, "wtypeId": 2, "base": 1, "id": 1, "note": "", "meta": {}}
	XTianqiQiyinEffects.mark(red, {"kind": "weapon", "seal": "hong", "key": "fixture_red_school"})
	return red


func _red_skill() -> void:
	var a := _actor()
	var s: XState = XState.current
	var n := []
	var bonus := []
	for on in [false, true]:
		_dress(s, a, "")
		a.equips[0] = _red_weapon() if on else null
		a.param_mark_dirty()
		a.read_touch()
		var lg := _fight(s, 85)
		n.append(_hits(lg, a, lg.act(a, _skill(3, 1), lg.enemies[0]), 311).size())
		XTianqiQiyinEffects.begin_action(lg, a, _skill(3, 1))
		XTianqiQiyinEffects._store(lg).act.hits = 2
		var sum := 0.0
		for o in XTianqiQiyinEffects.damage_ops(_skill(3, 1), a, lg.enemies[0]):
			if str(o.field) == "finalAdd":
				sum += float(o.value)
		bonus.append(sum)
	_check("red.skill_same", n == [3, 3] and bonus == [0.0, 0.0], [n, bonus])


func _feather() -> void:
	var s := _state(XRaven.ACTOR)
	XState.current = s
	var a: XActor = s.actor(XRaven.ACTOR)
	var got := []
	for myth in [false, true]:
		for combo in [false, true]:
			_dress(s, a, "dunfeng", [], 4, [COMBO] if combo else [])
			var lg := _fight(s, 86)
			XRaven._store()["myth"] = 3 if myth else 0
			var rec := XDB.rec("Skills", XRaven.FEATHER)
			var est := XSmartAI.new(lg, a).tq_hits(a, rec)
			got.append([_hits(lg, a, lg.act(a, rec, lg.enemies[0]), XRaven.FEATHER).size(), int(est)])
	_check("feather.2_3", got == [[2, 2], [2, 2], [3, 3], [3, 3]], got)


## 进出神话形态的当回合：实战、自动选招、敌我评估、卡面同一个数
func _feather_myth() -> void:
	var s := _state(XRaven.ACTOR)
	XState.current = s
	var a: XActor = s.actor(XRaven.ACTOR)
	_dress(s, a, "dunfeng")
	var lg := _fight(s, 88)
	var rec := XDB.rec("Skills", XRaven.FEATHER)
	var got := []
	for myth in [0, 3, 0]:
		XRaven._store()["myth"] = myth
		var ev := XBattleEval.new(lg, a, lg.actors, lg.enemies)
		var card := XTianqiSkillCategory._hits_of(rec, a)
		var logs: Array = lg.act(a, rec, lg.enemies[0])
		var again := logs.find_custom(func(x): return x is Dictionary and bool(x.get("recast", false)))  # 魂海刻度自带 5% 魔法回响，掷中会整招再放，只数首放
		got.append([_hits(lg, a, logs if again < 0 else logs.slice(0, again), XRaven.FEATHER).size(), int(XSmartAI.new(lg, a).tq_hits(a, rec)), int(ev.hits_of(rec)), int(card.main)])
	_check("feather.four_same", got == [[2, 2, 2, 2], [3, 3, 3, 3], [2, 2, 2, 2]], got)
	var d := "\n".join(PackedStringArray(XTianqiSkills.spec(XRaven.FEATHER).desc))
	_check("feather.desc", d.contains("打 2 段，神话形态时打 3 段") and not d.contains("合计"), d)


## 双持：杀戮之骨在副手也给攻速和第 3 回合；普攻不是数骨那一招时照那一招自己的折扣
func _bone_hands() -> void:
	var a := _actor()
	var s: XState = XState.current
	for main in [true, false]:
		_dress(s, a, "zhanfeng")
		var bone := XGear.create("weapon", 1861, s)
		a.equips[1] = a.equips[0] if main else bone
		if main:
			a.equips[0] = bone
		a.refresh_passive()
		a.param_mark_dirty()
		a.read_touch()
		var lg := _fight(s, 89)
		var v := []
		for t in 4:
			lg.turn = t + 1
			v.append(L.speed(a, a.attack_skill()))
			if t == 2:
				v.append(L.disc_pct(a, {"id": 3930}))
			lg.act(a, a.attack_skill(), lg.enemies[0])
		_check("bone.%s" % ("main" if main else "off"), a.attack_skill_id() == 4722 and L.gear_pct(a) == 100 and v == [15000, 15000, 20000, 10, 15000], [a.attack_skill_id(), L.gear_pct(a), v])


## 战中换装：红印摘下、戴上当场生效；普通人和战中换东西的三个人（屠苏、甚尔、宿傩）各一遍
func _swap_gear() -> void:
	for id in [_weak()[0], XTusu.ACTOR, XToji.ACTOR, XSukuna.ACTOR]:
		var s := _state(id)
		XState.current = s
		var a: XActor = s.actor(id)
		_dress(s, a, "zhanfeng")
		var zf = a.equips[0]
		var red := _red_weapon()
		var got := []
		for start in [true, false]:
			a.equips[0] = zf
			a.equips[1] = red if start else null
			a.param_mark_dirty()
			a.read_touch()
			var lg := _fight(s, 90)
			got.append([L.gear_pct(a), XTianqiQiyinEffects._has(lg, a, "extra_hits")])
			a.equips[1] = null if start else red
			a.param_mark_dirty()
			a.read_touch()
			got.append([L.gear_pct(a), XTianqiQiyinEffects._has(lg, a, "extra_hits")])
		_check("swap.%d" % id, got == [[100, true], [50, false], [50, false], [100, true]], got)


## 斧头帮主心法「万象灰烬」：学到的那版「金箍」祥云原来三项留着，另加战技回响 +10%，卡面、状态页、结算同一个数
func _xiangyun() -> void:
	var a := _actor()
	var s: XState = XState.current
	_dress(s, a, "")
	var base := [XTianqiEcho.chance(a, "zhan"), XTianqiEcho.chance(a, "mo")]
	a.learn_skill(4924)
	a.refresh_passive()
	var now := [XTianqiEcho.chance(a, "zhan"), XTianqiEcho.chance(a, "mo")]
	var page := XStatusPage.global_bonuses(a).filter(func(r): return str(r[0]).contains("回响"))
	var card := "\n".join(PackedStringArray(XTianqiSkills.spec(4924).desc)) + "\n" + "\n".join(PackedStringArray(XTianqiSkills.spec(4905).desc))
	a.forget_skill(4924)
	a.refresh_passive()
	_check("xiangyun.chance", base == [0.0, 0.0] and now == [10.0, 0.0] and page == [["战技回响", "10%"]], [base, now, page])
	_check("xiangyun.card", card.contains("祥云（物攻 +5%，暴击伤害 +12%，伤害 +7%，战技回响 +10%）") and card.contains("「祥云」额外获得战技回响 +10%"), card)
	var c := _cast(311, 0, 0, 0.099, 4924)
	_check("xiangyun.cast", c.echoes == 1 and c.rolls == 1 and _cast(311, 0, 0, 0.101, 4924).echoes == 0, c)


## 开领域、收领域的招不回响：再放会多砍一轮，或者（神灶）空放一遍。回响必中时放一次，不掷也不再放；同一个人的普通斩击照样回响
func _domain() -> void:
	XGojo.unlock_override = 1
	for c in [[10231, XSukuna.ACTOR, false], [10233, XSukuna.ACTOR, false], [10642, XGojo.ACTOR, false], [8048, 99, false], [10230, XSukuna.ACTOR, true]]:
		var s := _state(c[1])
		XState.current = s
		var a: XActor = s.actor(c[1])
		_dress(s, a, "dunfeng", [], 4, ["zhan", "mo"].map(func(v): return {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": v}}))
		var lg := Dice.new()
		lg.setup(_troop, s, XBattleRandom.create(XRandomStream.hex64(7)))
		for e in lg.enemies:
			e.add_param(0, 1e12)
			e.param_mark_dirty()
			e.recover_all()
			e.hp = e.mhp
		lg.turn = 1
		XAlienBattle.start(lg)
		a.recover_all()
		a.tp = a.max_tp()
		var logs := lg.act(a, XDB.rec("Skills", c[0]), lg.enemies[0])
		var n := logs.filter(func(x): return x is Dictionary and bool(x.get("recast", false))).size()
		var cast := logs.any(func(x): return x is Dictionary and x.get("type") == "action")  # 真放出来了才算数
		_check("domain.%d" % c[0], cast and (n == 1 and lg.rolls == 1) if c[2] else (n == 0 and lg.rolls == 0), [cast, n, lg.rolls, _hits(lg, a, logs, c[0]).size(), logs.map(func(x): return x.get("type") if x is Dictionary else null)])
	XGojo.unlock_override = -1


## 两件同戴取高的那份（逐对）；杀戮之骨按当下实际值：平时五成、第 3 回合全额
func _best_gear() -> void:
	var a := _actor()
	var s: XState = XState.current
	var make := {
		"zhanfeng": func(): return B.make("zhanfeng", "seal", s), "zhihu": func(): return B.make("zhihu", "seal", s), "seal": _red_weapon,
		"bone": func(): return XGear.create("weapon", 1861, s),
		"combo": func():
			var it := B.make("dunfeng", "seal", s)
			XTianqiAffixRoll.set_affixes(it, [COMBO])
			return it,
		"trait": func(): return {"kind": "weapon", "name": "t", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [{"code": 34, "dataId": 0, "value": 1}], "etypeId": 1, "wtypeId": 2, "base": 1, "id": 1, "note": "", "meta": {}, "tq_reward": {"kind": "t"}}}
	var keys: Array = make.keys()
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			_dress(s, a, "")
			var pair := [keys[i], keys[j]]
			if pair[1] == "bone":
				pair.reverse()  # 数骨只认主手
			for k in 2:
				var it: Dictionary = make[pair[k]].call()
				if not it.has("tq_reward"):
					s.register_gear(it)
				a.equips[k] = it
			a.refresh_passive()
			a.param_mark_dirty()
			a.read_touch()
			_check("best.%s+%s" % pair, L.gear_pct(a) == 100, L.gear_pct(a))
			if pair[0] == "bone":
				var lg := _fight(s, 87)
				var v := []
				for t in 3:
					lg.turn = t + 1
					v.append(L.speed(a, a.attack_skill()))
					lg.act(a, a.attack_skill(), lg.enemies[0])
				_check("best.%s+%s.turns" % pair, v == [15000, 15000, 20000], v)
