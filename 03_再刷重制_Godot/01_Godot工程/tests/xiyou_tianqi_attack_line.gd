extends Node
## T863 普攻流第一张（卡 P1）专项：道法连击、赤铜指虎、名单折扣、甚尔整套、自带封顶、换普攻秘籍、千刃乱雨、熟练封顶、转火、破甲、马宝国。
## 比伤害一律同种子两边各打一场逐段除；血量调到很大，段与段之间不受残血影响。

const L := preload("res://modes/xiyou/core/tianqi_attack_line.gd")
const B := preload("res://modes/xiyou/core/tianqi_breaker_weapons.gd")

var results: Array = []
var _states := {}
var _troop := 2


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})
	if not ok:
		print("FAIL_NOW:%s -> %s" % [name, str(detail).left(600)])


func _weak() -> Array:
	return XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id) and L._d().actors.get(str(id)) == null)


func _state(id: int) -> XState:
	if _states.has(id):
		return _states[id]
	seed(863)
	var w := _weak()
	var lineup := [w[0], w[1], w[2]]
	var s := XTianqi.start_new_game(3, "lianyu", lineup)
	XTianqi.take_pending()
	XState.current = s
	for x in lineup + [id]:
		if not s.party.has(int(x)):
			XTianqi._joining = true
			s.add_actor(int(x))
			XTianqi._joining = false
	if not s.battle_slots.has(id):
		s.set_battle_slot(0, id)
	s.map_id = 4
	var a: XActor = s.actor(id)
	a.change_level_mv(80)
	a.add_param(0, 1000000.0)
	for p in [2, 4]:
		a.add_param(p, 5000.0)
	_states[id] = s
	return s


## 换兵器（key 空＝空手）、道法、境界
func _dress(s: XState, a: XActor, key: String, daofa: Array = [], realm := 4, affixes: Array = []) -> void:
	XState.current = s
	a.keep_unequippable = true
	a.equips[0] = null
	a.equips[1] = null
	seed(863)  # 两边做出来的兵器一样
	if key != "":
		var it := B.make(key, "seal", s)
		s.register_gear(it)
		XTianqiAffixRoll.set_affixes(it, affixes)
		a.equips[0] = it
	var d := XZhenqi.data(a)
	d["brand_realm"] = realm
	d["brand"] = XTianqiBrand.node_of(realm)
	d["brand_carved"] = 1
	d.erase(XTianqiBrandRealm.KEY)
	d.daofa = {}
	d.daofaStages = {}
	d.spec = {}
	for i in daofa.size():
		d.daofa[daofa[i]] = 1
		d.daofaStages[daofa[i]] = [1, 3, 5][i]
		XZhenqi.learn_key(a, "daofa:" + daofa[i])
	XZhenqi.refresh_rewards(a)
	a.param_mark_dirty()
	a.refresh_passive()
	a.read_touch()


func _fight(s: XState, sd: int, foes := 2) -> XBattleLogic:
	XState.current = s
	for m in s.members():
		m.recover_all()
	seed(sd)
	var lg := XBattleLogic.new()
	lg.setup(_troop, s, XBattleRandom.create(XRandomStream.hex64(sd)))
	while lg.alive(lg.enemies).size() < foes and _troop < 200:
		_troop += 1
		lg = XBattleLogic.new()
		lg.setup(_troop, s, XBattleRandom.create(XRandomStream.hex64(sd)))
	for e in lg.enemies:
		e.add_param(0, 1e12)
		e.param_mark_dirty()
		e.recover_all()
		e.hp = e.mhp
	lg.turn = 1
	XAlienBattle.start(lg)
	return lg


func _hits(lg: XBattleLogic, a: XActor, logs: Array, id := 0) -> Array:
	return logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and x.get("target") is XEnemy and (id == 0 or int(x.skill.get("id", 0)) == id)) \
		.map(func(h): return [lg.enemies.find(h.target), float(h.hp), bool(h.missed) or bool(h.evaded)])


func _plain(a: XActor, seq := true) -> Dictionary:
	var sk := a.attack_skill().duplicate(true)
	sk.successRate = 100
	if not seq:
		sk.erase("yepSeq")
	return sk


func _run() -> void:
	# T900 起养成开关默认开：高层新人起步就有技能等级，这里核的是 0 级下数和没开普攻等级时的临时封顶，先关掉（开着的在 xiyou_tianqi_attack_level）
	XTianqiSkillLevel.ENABLED = false
	XTianqiSkillAffix.ENABLED = false
	XTianqiSkillPeak.ENABLED = false
	XTianqiAttackLine.LEVEL = false
	XTianqiFukong.test_free_route = true  # T920 选路锁死后，测试反复切路线的口子
	XMessageBox.auto = true
	XTianqiBalance.data()["combat_rules"]["enemy_hp_pct"] = 100
	var only: Array = Array(OS.get_cmdline_user_args()).filter(func(x): return x.begins_with("--only=")).map(func(x): return x.substr(7))
	for f in [_numbers, _segments, _cap4, _toji, _raven, _warm, _derived, _mastery, _blade, _desc, _redirect, _kills, _pojia, _mabaoguo, _sources, _xueyue, _dawn, _friendly, _replaced_desc, _relic_toji, _thrusts, _west]:
		if only.is_empty() or only[0].split(",").has(f.get_method()):
			var t0 := Time.get_ticks_msec()
			f.call()
			print("GROUP %s %dms" % [f.get_method(), Time.get_ticks_msec() - t0])
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		print("%s:%s -> %s" % ["PASS" if x.passed else "FAIL", x.name, str(x.detail).left(300)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


# ---- 次数、折扣（只读） ----

func _numbers() -> void:
	var id: int = _weak()[0]
	var s := _state(id)
	var a: XActor = s.actor(id)
	_dress(s, a, "")
	var sk := a.attack_skill()
	var base := XBattleLogic.attack_repeats(a, sk, 1)
	_dress(s, a, "", ["lianji"])
	_check("num.lianji_one", XBattleLogic.attack_repeats(a, sk, 1) == base + 1 and a.attack_times_add() == float(base - 1), [base, XBattleLogic.attack_repeats(a, sk, 1), a.attack_times_add()])
	_check("num.lianji_rate_full", L.plan(null, a, sk, base + 1).tail == [1.0], L.plan(null, a, sk, base + 1))
	L.LIANJI = false
	_check("num.lianji_switch_off", XBattleLogic.attack_repeats(a, sk, 1) == base and L.plan(null, a, sk, base).tail.is_empty())
	L.LIANJI = true
	_dress(s, a, "", ["lianji"], 3)
	_check("num.lianji_half_before_realm4", L.plan(null, a, sk, base + 1).tail == [0.5], L.plan(null, a, sk, base + 1))
	_dress(s, a, "zhihu")
	_check("num.zhihu_one", XBattleLogic.attack_repeats(a, sk, 1) == base + 1 and a.attack_times_add() == float(base - 1))
	L.ZHIHU = false
	_check("num.zhihu_switch_off", XBattleLogic.attack_repeats(a, sk, 1) == base)
	L.ZHIHU = true
	_dress(s, a, "zhihu", [], 4, [{"key": "combo", "tier": 4, "grade": "perfect", "extra": {}}])
	_check("num.zhihu_shares_gear_slot", XBattleLogic.attack_repeats(a, sk, 1) == base + 1, XBattleLogic.attack_repeats(a, sk, 1))
	_dress(s, a, "zhihu", ["lianji"])
	_check("num.both", XBattleLogic.attack_repeats(a, sk, 1) == base + 2 and L.plan(null, a, sk, base + 2).tail == [1.0, 1.0])
	_check("num.skill_not_touched", XBattleLogic.attack_repeats(a, XDB.rec("Skills", 311), 1) == 1)
	# 自带封顶
	var own := a.attack_times_add()
	var row: Dictionary = {"code": 34, "dataId": 0, "value": 3.0}
	var st := XDB.rec("States", 1642)
	var keep: Array = st.traits
	st.traits = [row]
	a.state_ids.append(1642)
	a.param_mark_dirty()
	a.read_touch()
	var capped := a.attack_times_add()
	L.OWN_CAP = false
	var free := a.attack_times_add()
	L.OWN_CAP = true
	row.value = -9.0
	a.read_touch()
	var neg := a.attack_times_add()
	st.traits = keep
	a.state_ids.erase(1642)
	a.read_touch()
	_check("num.own_cap", capped == 1.0 and free == own + 3.0 and neg == 0.0, [own, capped, free, neg])
	# 名单折扣
	for p in [[106, 0.05], [45, 0.1], [70, 0.2], [182, 0.3], [109, 0.43], [159, 0.65], [13, 0.7], [181, 0.75], [60, 0.75], [90, 0.75], [54, 0.8], [104, 1.0], [4, 1.0]]:
		var x := _state(int(p[0])).actor(int(p[0]))
		XState.current = _state(int(p[0]))
		_check("num.rate.%d" % p[0], is_equal_approx(L.rate_of(x, {"id": 1}), float(p[1])), L.rate_of(x, {"id": 1}))
	var zz: XActor = _state(45).actor(45)
	XState.current = _state(45)
	L.DISCOUNT = false
	_check("num.discount_switch_off", L.rate_of(zz, {"id": 1}) == 1.0)
	L.DISCOUNT = true
	var lb: XActor = _state(6).actor(6)
	XState.current = _state(6)
	_check("num.book_lvbu", L.rate_of(lb, {"id": 3521}) == 1.0 and is_equal_approx(L.rate_of(lb, {"id": 3931}), 0.1), [L.rate_of(lb, {"id": 3521}), L.rate_of(lb, {"id": 3931})])
	XState.current = s
	_check("num.book", [3930, 3931, 6170, 6181, 3521, 4769, 4771, 4782].all(func(k): return is_equal_approx(L.rate_of(a, {"id": k}), 0.1)))
	_check("num.replace_by_skill", is_equal_approx(L.rate_of(a, {"id": 7313}), 0.1) and is_equal_approx(L.rate_of(a, {"id": 3649}), 0.5) and is_equal_approx(L.rate_of(a, {"id": 3889}), 0.4) and is_equal_approx(L.rate_of(a, {"id": 7508}), 0.25) and L.rate_of(a, {"id": 1969}) == 1.0)
	var worn = a.equips[0]
	for p in [[1709, 0.1], [1707, 0.1], [1612, 0.5]]:
		a.equips[0] = XGear.create("weapon", int(p[0]), s)
		a.param_mark_dirty()
		_check("num.replace_weapon.%d" % p[0], a.attack_skill_id() > 1 and is_equal_approx(L.rate_of(a, a.attack_skill()), float(p[1])), [a.attack_skill_id(), L.rate_of(a, a.attack_skill())])
	a.equips[0] = worn
	a.param_mark_dirty()
	L.BOOK_DISCOUNT = false
	_check("num.book_switch_off", L.rate_of(a, {"id": 3931}) == 1.0)
	L.BOOK_DISCOUNT = true


# ---- 真打逐段比 ----

## 同种子打一次主动普攻，返回 [[敌人序号, 伤害, 没中], …]
func _shot(id: int, key: String, daofa: Array, realm: int, sd: int, seq := true, prep := Callable()) -> Array:
	var s := _state(id)
	var a: XActor = s.actor(id)
	_dress(s, a, key, daofa, realm)
	var lg := _fight(s, sd)
	if prep.is_valid():
		prep.call(lg, a)
	var sk := _plain(a, seq)
	var out := _hits(lg, a, lg.act(a, sk, lg.enemies[0]), int(sk.id))
	return out


func _segments() -> void:
	var id: int = _weak()[0]
	_shot(id, "", ["lianji"], 4, 21)  # 新档第一场的开战状态和后面不同，先空打一场
	for seq in [true, false]:
		var tag := "seq" if seq else "plain"
		# 同种子只改这一下的比例（表里 100 → 50），逐段除
		var full := _shot(id, "", ["lianji"], 4, 21, seq)
		L._d()["lianji_pct"] = 50
		var half := _shot(id, "", ["lianji"], 4, 21, seq)
		L._d()["lianji_pct"] = 100
		_check("seg.%s.lianji_count" % tag, half.size() == full.size() and full.size() == _shot(id, "", [], 4, 21, seq).size() + 1, [half, full])
		_check("seg.%s.lianji_last_half" % tag, not half.is_empty() and absf(half[-1][1] / full[-1][1] - 0.5) < 0.01 and half[0][1] == full[0][1], [half, full])
	# 椰羊：每多一下 5%
	var on := _shot(106, "zhihu", ["lianji"], 4, 22)
	L.DISCOUNT = false
	var off := _shot(106, "zhihu", ["lianji"], 4, 22)
	L.DISCOUNT = true
	var r := []
	for i in on.size():
		r.append(snappedf(on[i][1] / maxf(1.0, off[i][1]), 0.01))
	_check("seg.106.discount", on.size() == off.size() and on.size() >= 3 and r.slice(-2).all(func(x): return x > 0.03 and x < 0.07), [on, off, r])


func _cap4() -> void:
	# 渡鸦、椰羊、诛仙、五条悟、小猫剑圣＋云裳：全都带上，单次普攻每个目标不超过 4 下
	var seen := {}
	for id in [XRaven.ACTOR, 106, 162, 180, XCat.ACTOR, XYunshang.ACTOR, _weak()[0]]:
		var s := _state(id)
		var a: XActor = s.actor(id)
		if id == XYunshang.ACTOR and not a.skill_ids.has(XYunshang.DOUBLE):
			a.skill_ids.append(XYunshang.DOUBLE)
		_dress(s, a, "")
		var n0 := XBattleLogic.attack_repeats(a, a.attack_skill(), 1)
		_dress(s, a, "zhihu", ["lianji"])
		var lg := _fight(s, 31)
		var sk := a.attack_skill()
		var times := XYunshang.repeats(a, sk, XRaven.repeats(a, sk, XBattleLogic.attack_repeats(a, sk, 1)))
		var p := L.plan(lg, a, sk, times)
		var logs := lg.act(a, _plain(a), lg.enemies[0])
		seen[id] = [int(sk.id), n0, times, p, _hits(lg, a, logs, int(sk.id)).size()]
		_check("cap4.%d" % id, int(p.times) <= 4 and int(p.times) >= mini(4, n0 + 2), seen[id])
	print("CASES=%s" % JSON.stringify(seen))


func _toji() -> void:
	var s := _state(XToji.ACTOR)
	var a: XActor = s.actor(XToji.ACTOR)
	var gains := []
	for i in 4:
		var id: int = XToji.MAIN[i]
		var rows := []
		for on in [false, true]:
			_dress(s, a, "zhihu" if on else "", ["lianji"] if on else [])
			L.ZHIHU = false if not on else true
			a.state_ids.assign(a.state_ids.filter(func(x): return not XActor.TOJI_SHAPES.has(x)) + [XActor.TOJI_SHAPES[i]])
			var lg := _fight(s, 41)
			a.state_ids.assign(a.state_ids.filter(func(x): return not XActor.TOJI_SHAPES.has(x)) + [XActor.TOJI_SHAPES[i]])
			a.read_touch()
			var m := L.toji_mult(lg, a, XDB.rec("Skills", id))
			rows.append([a.attack_skill_id(), m, _hits(lg, a, lg.act(a, XDB.rec("Skills", id), lg.enemies[0]), id).filter(func(h): return h[0] == 0).size()])
		L.ZHIHU = true
		gains.append(snappedf(rows[1][1] / rows[0][1], 0.0001))
		_check("toji.%d.count_same" % id, rows[0][2] == rows[1][2] and rows[0][0] == id, rows)
	_check("toji.same_gain", gains.all(func(g): return g == gains[0]) and is_equal_approx(gains[0], 1.1), gains)
	# 真打：整套涨幅＝开关两边逐段比（段数都按 TOJI_WHOLE 开，比名单里那 5% 有没有乘上）
	_dress(s, a, "", ["lianji"])
	var hit := func(pct: int) -> Array:
		L._d().actors["171"].extra_pct = pct
		var lg := _fight(s, 42)
		return _hits(lg, a, lg.act(a, a.attack_skill(), lg.enemies[0]), a.attack_skill_id())
	var x: Array = hit.call(5)
	var y: Array = hit.call(100)
	L._d().actors["171"].extra_pct = 5
	_check("toji.damage_multiplied", x.size() == y.size() and not x.is_empty() and absf(y[0][1] / x[0][1] - 2.0 / 1.05) < 0.01, [x, y])
	L.TOJI_WHOLE = false
	var lg2 := _fight(s, 42)
	var z := _hits(lg2, a, lg2.act(a, a.attack_skill(), lg2.enemies[0]), a.attack_skill_id())
	L.TOJI_WHOLE = true
	_check("toji.switch_off_adds_segment", z.size() == x.size() + 1, [x.size(), z.size()])


func _raven() -> void:
	var s := _state(XRaven.ACTOR)
	var a: XActor = s.actor(XRaven.ACTOR)
	var run := func(lian: bool) -> Array:
		L.LIANJI = lian
		L.ZHIHU = lian
		_dress(s, a, "zhihu", ["lianji"])
		var lg := _fight(s, 51)
		var out := _hits(lg, a, lg.act(a, XDB.rec("Skills", XRaven.FEATHER), lg.enemies[0]), XRaven.FEATHER)
		L.LIANJI = true
		L.ZHIHU = true
		return out
	run.call(true)  # 先空打一场，理由同 _segments
	var x: Array = run.call(true)
	var y: Array = run.call(false)
	_check("raven.feather_untouched", not x.is_empty() and x == y, [x, y])


func _warm() -> void:
	var id: int = _weak()[0]
	var s := _state(id)
	var a: XActor = s.actor(id)
	_dress(s, a, "zhihu")
	var lg := _fight(s, 61)
	var got := []
	for i in 6:
		lg.turn = i + 1
		var atk := _plain(a)
		atk.hitType = 0
		var hh := _hits(lg, a, lg.act(a, atk, lg.enemies[0]))
		got.append(snappedf(L.warm_bonus(lg, a), 0.001))
	_check("warm.stacks_once_per_act_cap20", got == [0.05, 0.1, 0.15, 0.2, 0.2, 0.2], got)
	var skill_ops := L.damage_ops(XDB.rec("Skills", 311), a, lg.enemies[0])
	var atk_ops := L.damage_ops(a.attack_skill(), a, lg.enemies[0])
	_check("warm.attack_only", skill_ops.is_empty() and atk_ops.size() == 1 and str(atk_ops[0].field) == "finalAdd", [skill_ops, atk_ops])
	L.ZHIHU = false
	_check("warm.switch_off", L.damage_ops(a.attack_skill(), a, lg.enemies[0]).is_empty())
	L.ZHIHU = true
	var y := _state(106)
	var b: XActor = y.actor(106)
	_dress(y, b, "zhihu")
	var lg2 := _fight(y, 62)
	B._unit(lg2, b).warm = 4
	_check("warm.half_for_106", is_equal_approx(L.warm_bonus(lg2, b), 0.1), L.warm_bonus(lg2, b))


## 反击、怒击（强制普攻）、追加普攻只打原来的下数，不叠热手
func _derived() -> void:
	var id: int = _weak()[0]
	var s := _state(id)
	var a: XActor = s.actor(id)
	_dress(s, a, "")
	var base := XBattleLogic.attack_repeats(a, a.attack_skill(), 1)
	_dress(s, a, "zhihu", ["lianji"])
	var lg := _fight(s, 71)
	var forced := _hits(lg, a, lg.execute(a, _plain(a), lg.enemies[0], true), int(a.attack_skill_id()))
	_check("derived.forced_attack_base_hits", forced.size() == base and L.warm_bonus(lg, a) == 0.0, [base, forced.size(), L.warm_bonus(lg, a)])
	# 敌人行动里（反击窗口）、派生里、行动执行完之后（钥匙串、雷火弹）
	B.act_begin(lg, lg.enemies[0], lg.enemies[0].attack_skill())
	_check("derived.in_enemy_act", XBattleLogic.attack_repeats(a, a.attack_skill(), 1) == base)
	B.main_end(lg)
	B.act_end(lg)
	B.act_begin(lg, a, a.attack_skill())
	var main_n := XBattleLogic.attack_repeats(a, a.attack_skill(), 1)
	B.deriving += 1
	var bolt_n := XBattleLogic.attack_repeats(a, a.attack_skill(), 1)
	B.deriving -= 1
	B.main_end(lg)
	var after_n := XBattleLogic.attack_repeats(a, a.attack_skill(), 1)
	B.act_end(lg)
	_check("derived.only_main", [main_n, bolt_n, after_n] == [base + 2, base, base], [main_n, bolt_n, after_n])


func _mastery() -> void:
	for p in [[172, 1.25], [154, 1.15], [150, 1.05], [155, 1.05], [70, 1.0], [4, 1.3], [171, 1.3], [152, 1.0]]:
		var s := _state(int(p[0]))
		XState.current = s
		var a: XActor = s.actor(int(p[0]))
		var v := L.mastery(a.attack_skill(), a, 1000.0, 1300.0)
		_check("mastery.%d" % p[0], is_equal_approx(v, 1000.0 * float(p[1])) and L.mastery({"id": 311}, a, 1000.0, 1300.0) == 1300.0, v)
	L.MASTERY_CLAMP = false
	var z: XActor = _state(70).actor(70)
	XState.current = _state(70)
	_check("mastery.switch_off", L.mastery(z.attack_skill(), z, 1000.0, 1300.0) == 1300.0)
	L.MASTERY_CLAMP = true


## 千刃乱雨：出手的人挂着 1642，多打的那一下不另扣血
func _blade() -> void:
	var s := _state(45)
	var a: XActor = s.actor(45)
	_dress(s, a, "", ["lianji"])
	var run := func(on: bool) -> Array:
		L.BLADE_RAIN = on
		var lg := _fight(s, 81)
		var e: XEnemy = lg.enemies[0]
		lg._state_add(a, L.BLADE_STATE)  # 状态在出手的人身上，打中谁扣谁
		a.param_refresh()
		var n := [0]
		XStateEffects.observer = func(phase, sid, _h, _c): n[0] += 1 if phase in ["confirm", "establish"] and int(sid) == L.BLADE_STATE else 0
		var hits := _hits(lg, a, lg.act(a, _plain(a), e), a.attack_skill_id())
		XStateEffects.observer = Callable()
		L.BLADE_RAIN = true
		return [n[0], hits.size()]
	var off: Array = run.call(false)
	var on: Array = run.call(true)
	_check("blade.skip_extra_hit", off[1] == on[1] and off[0] > 0 and on[0] * off[1] == off[0] * (off[1] - 1), [on, off])


func _desc() -> void:
	var id: int = _weak()[0]
	var s := _state(id)
	XState.current = s
	var fresh := B.make("zhihu", "seal", s)
	_check("desc.fresh", str(fresh.description).contains("热手") and str(fresh.description).contains("攻击次数 +1"), fresh.description)
	# 旧档的指虎：背包、身上、星级仓库
	L.ZHIHU = false
	var old := B.make("zhihu", "seal", s)
	L.ZHIHU = true
	_check("desc.old_text", not str(old.description).contains("热手"), old.description)
	var worn := old.duplicate(true)
	var bag := old.duplicate(true)
	var a: XActor = s.actor(id)
	a.equips[0] = worn
	s.gear.append(bag)
	var n := B.refresh_desc(s)
	var star := old.duplicate(true)
	_check("desc.refresh_bag_and_worn", n >= 2 and str(a.equips[0].description).contains("热手") and str(bag.description).contains("热手") and B.refresh_desc(s) == 0, n)
	_check("desc.refresh_star", B.refresh_item(star) and str(star.description).contains("热手") and str(star.description).contains("攻击次数 +1"), star.description)
	L.ZHIHU = false
	_check("desc.switch_back", B.refresh_item(star) and str(star.description) == str(old.description))
	L.ZHIHU = true
	# 旧档悟过连击的：不用动存档，说明和效果都是新的
	_dress(s, a, "", ["lianji"])
	_check("desc.lianji", L.lianji_text(a) == "主动普攻的攻击次数 +1，多出的一击造成 100% 伤害", L.lianji_text(a))
	var t: XActor = _state(XToji.ACTOR).actor(XToji.ACTOR)
	_dress(_state(XToji.ACTOR), t, "", ["lianji"])
	_check("desc.lianji_toji", L.lianji_text(t).contains("整套伤害 +5%"), L.lianji_text(t))
	XState.current = s


# ---- 转火 ----

func _redirect() -> void:
	var id: int = _weak()[0]
	var s := _state(id)
	var a: XActor = s.actor(id)
	_dress(s, a, "")
	for seq in [true, false]:
		var tag := "seq" if seq else "plain"
		var run := func(on: bool) -> Array:
			L.REDIRECT = on
			var lg := _fight(s, 91, 3)
			var e := lg.enemies
			e[0].hp = 1.0
			e[1].hp = 3.0
			e[2].hp = 2.0
			var sk := _plain(a, seq)
			sk.hitType = 0
			var logs := []
			B.act_begin(lg, a, sk)
			if seq:
				lg.cast_sequence(a, sk, [e[0], e[0], e[0], e[0]], logs, false, false, [], 4)
			else:
				lg.cast_segments(a, sk, [e[0]], 4, logs)
			B.main_end(lg)
			B.act_end(lg)
			L.REDIRECT = true
			return _hits(lg, a, logs, int(sk.id)).map(func(h): return h[0])
		var on: Array = run.call(true)
		_check("redirect.%s.low_hp_first" % tag, on.slice(0, 3) == [0, 2, 1], on)
		var off: Array = run.call(false)
		_check("redirect.%s.switch_off" % tag, off.all(func(x): return x == 0), off)
	# 技能不转；再放不转；挑衅者优先
	var lg := _fight(s, 92, 3)
	var e := lg.enemies
	e[0].hp = 0.0
	e[0].immortal = true
	e[1].hp = 3.0
	e[2].hp = 2.0
	var atk := a.attack_skill()
	B.act_begin(lg, a, atk)
	_check("redirect.pick", is_same(L.redirect(lg, a, atk, e[0]), e[2]))
	_check("redirect.skill_no", L.redirect(lg, a, XDB.rec("Skills", 311), e[0]) == null)
	_check("redirect.standing_no", L.redirect(lg, a, atk, e[1]) == null)
	XTianqiLedger.push_recast(lg)
	_check("redirect.recast_no", L.redirect(lg, a, atk, e[0]) == null)
	XTianqiLedger.pop_recast(lg)
	e[2].hidden = true
	_check("redirect.hidden_no", is_same(L.redirect(lg, a, atk, e[0]), e[1]))
	e[2].hidden = false
	# 有活着的挑衅者：不管血多血少都转给它；挑衅者就是刚倒的那只时照常先打血少的
	XTianqiPlagueAlien._logic_ref = weakref(lg)
	lg.set_meta(XTianqiPlagueAlien.META, {"units": {e[1]: {"kind": "taunt", "idx": 1}}, "marks": {}})
	_check("redirect.taunter_first", is_same(L.redirect(lg, a, atk, e[0]), e[1]))
	lg.set_meta(XTianqiPlagueAlien.META, {"units": {e[0]: {"kind": "taunt", "idx": 1}}, "marks": {}})
	_check("redirect.fallen_taunter", is_same(L.redirect(lg, a, atk, e[0]), e[2]))
	lg.remove_meta(XTianqiPlagueAlien.META)
	B.main_end(lg)
	_check("redirect.not_main_no", L.redirect(lg, a, atk, e[0]) == null)
	B.act_end(lg)


## 连杀 2 只：每次行动限一次的只触发一次，击杀类每只一次
func _kills() -> void:
	var id: int = _weak()[0]
	var s := _state(id)
	var a: XActor = s.actor(id)
	_dress(s, a, "zhihu", ["lianji"])
	var lg := _fight(s, 95, 3)
	var e := lg.enemies
	e[0].hp = 1.0
	e[1].hp = 1.0
	a.tp = 0.0
	var sk := _plain(a)
	sk.hitType = 0
	var logs := lg.act(a, sk, e[0])
	var on: Array = _hits(lg, a, logs, int(sk.id)).map(func(h): return h[0])
	var falls := logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "collapse" or str(x.get("type", "")) == "hit" and bool(x.get("died", false))).map(func(x): return lg.enemies.find(x.target))
	_check("kills.two_down", e[0].is_dead() and e[1].is_dead() and on.slice(0, 3) == [0, 1, 2], [on, falls])
	_check("kills.collapse_once_each", falls.count(0) == 1 and falls.count(1) == 1, falls)
	_check("kills.warm_once", is_equal_approx(L.warm_bonus(lg, a), 0.05), L.warm_bonus(lg, a))


	# 斩获（一次行动只回一次）、饮魔（同）：打倒 1 只和连打倒 2 只，出手者回的一样多
	_dress(s, a, "zhihu", ["lianji"], 4, [{"key": "harvest", "tier": 4, "grade": "perfect", "extra": {}}])
	var back := []
	for n in 3:
		var lg2 := _fight(s, 96, 3)
		for i in n:
			lg2.enemies[i].hp = 1.0
		a.hp = 1.0
		a.mp = 0.0
		lg2.act(a, sk, lg2.enemies[0])
		back.append([lg2.enemies.filter(func(x): return x.is_dead()).size(), a.hp, a.mp])
	_check("kills.harvest_once_per_act", back[0][0] == 0 and back[1][0] == 1 and back[2][0] == 2 and back[1][1] > back[0][1] and back[1][1] == back[2][1] and back[1][2] == back[2][2], back)
	# 入殓师：每只死怪各触发一次
	_dress(s, a, "", ["lianji"])
	var w := XGear.create("weapon", 1200, s)
	w["instanceId"] = "t863_burial"
	w["tianqi_affixes"] = [{"key": "combo", "tier": 4, "grade": "perfect", "extra": {}}]
	w["runewords"] = [13]
	w["runewordName"] = str(XTianqiRunewords.recipe_by_id(13).name)
	w["_rw_clean"] = true
	a.equips[0] = w
	a.param_mark_dirty()
	a.refresh_passive()
	a.read_touch()
	var lg3 := _fight(s, 97, 3)
	lg3.enemies[0].hp = 1.0
	lg3.enemies[1].hp = 1.0
	lg3.act(a, sk, lg3.enemies[0])
	var st: Dictionary = lg3.get_meta(XTianqiRunewordSigs.META_KEY, {})
	_check("kills.burial_once_each", st.get("burial_counted", {}).size() == 2 and (st.get("burial_pending", []) as Array).is_empty() and st.burial.has(lg3.enemies[2]), [st.get("burial_counted", {}).size(), st.get("burial", {}).size()])


# ---- 破甲（T860） ----

func _pojia() -> void:
	var w := _weak()
	var id: int = w[0]
	var s := _state(id)
	var a: XActor = s.actor(id)
	_dress(s, a, "", ["pojia"])
	_check("pojia.owned", a.attack_states().has(L.POJIA_STATE) and XTianqiBrandRealm.has_tianqi_daofa(a, "pojia"), a.attack_states())
	# 数一遍：启封名单里能放的对敌伤害招，有没有带「攻击附带状态」
	var all := {}
	var no_mark := {}
	for sid in XTianqiSkills._skills:
		var r := XDB.rec("Skills", int(sid))
		if r.is_empty() or not int(r.get("occasion", 3)) in [0, 1] or not int(r.get("damage", {}).get("type", 0)) in [1, 5] or not int(r.get("scope", 0)) in range(1, 7):
			continue
		all[int(sid)] = true
		if not r.get("effects", []).any(func(x): return int(x.code) == 21 and int(x.dataId) == 0):
			no_mark[int(sid)] = true
	print("POJIA_SCAN=%s" % JSON.stringify({"attack_skills": all.size(), "no_mark": no_mark.size(), "ids": no_mark.keys()}))
	_check("pojia.scan", all.size() > 100, [all.size(), no_mark.size()])
	var bare := _plain(a)
	bare.effects = []
	bare.hitType = 0
	bare.id = 98863
	var marked := bare.duplicate(true)
	marked.effects = [{"code": 21, "dataId": 0, "value1": 1.0, "value2": 0.0}]
	var run := func(on: bool, sk: Dictionary, how: Callable) -> Array:
		L.POJIA_ALL = on
		var n := []
		for sd in 6:
			var lg := _fight(s, 100 + sd)
			for x in lg.enemies:
				x.state_ids.erase(L.POJIA_STATE)
			how.call(lg, sk)
			n.append(lg.enemies.map(func(x): return x.state_ids.has(L.POJIA_STATE)))
		L.POJIA_ALL = true
		return n
	var act := func(lg, sk): lg.act(a, sk, lg.enemies[0])
	var m_on: Array = run.call(true, marked, act)
	var b_on: Array = run.call(true, bare, act)
	var m_off: Array = run.call(false, marked, act)
	var b_off: Array = run.call(false, bare, act)
	_check("pojia.unmarked_skill_lands", b_on.any(func(x): return x[0]) and b_on == m_on, [b_on, m_on])
	_check("pojia.switch_off_only_marked", not b_off.any(func(x): return x[0]) and m_off.any(func(x): return x[0]), [b_off, m_off])
	_check("pojia.only_target", b_on.all(func(x): return not x[1]), b_on)
	# 反击（敌人行动里我方直接 apply）、派生、再放：不挂
	var counter := func(lg, sk):
		B.act_begin(lg, lg.enemies[0], lg.enemies[0].attack_skill())
		lg.apply(a, sk, lg.enemies[0])
		B.main_end(lg)
		B.act_end(lg)
	var recast := func(lg, sk):
		XTianqiLedger.push_recast(lg)
		lg.execute(a, sk, lg.enemies[0])
		XTianqiLedger.pop_recast(lg)
	for p in [["counter", counter], ["recast", recast]]:
		var got: Array = run.call(true, marked, p[1])
		_check("pojia.%s_no" % p[0], not got.any(func(x): return x[0]), got)


func _mabaoguo() -> void:
	var s := _state(60)
	var a: XActor = s.actor(60)
	_dress(s, a, "")
	var run := func(on: bool) -> Array:
		XTianqiBase.TUNE_T863 = on
		XTianqiSkills.reload_table()
		XState.current = s
		var lg := _fight(s, 111)
		var sk := XDB.rec("Skills", 3896).duplicate(true)
		sk.hitType = 0
		var logs := lg.act(a, sk, lg.enemies[0])
		var hits := logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and int(x.skill.get("id", 0)) == 3896)
		return [hits.filter(func(h): return h.target is XActor).size(), hits.filter(func(h): return is_same(h.target, lg.enemies[0])).size(), hits.size()]
	var fixed: Array = run.call(true)
	var old: Array = run.call(false)
	XTianqiBase.TUNE_T863 = true
	XTianqiSkills.reload_table()
	_check("mabaoguo.all_on_target", fixed[0] == 0 and fixed[1] == fixed[2] and fixed[1] % 6 == 0 and fixed[1] > 0, fixed)
	_check("mabaoguo.switch_off_old", old[0] > 0, old)
	# 同类：启封改写过的对敌招没有别的段写成我方
	var bad := []
	for sid in XTianqiSkills._skills:
		var r := XDB.rec("Skills", int(sid))
		if not int(r.get("scope", 0)) in range(1, 7) or not r.get("yepSeq") is Dictionary:
			continue
		for ph in r.yepSeq:
			for c in r.yepSeq[ph]:
				if str(c[0]).to_lower() == "action effect" and c.size() > 1 and not c[1].is_empty() and ["actors", "friends", "allies", "all actors"].has(str(c[1][0]).to_lower()):
					bad.append(int(sid))
	_check("mabaoguo.no_other", bad.is_empty(), bad)


## 全部能换普攻的来源：换上的技能号都要在 attack_line.replace 里有折扣或登记豁免。新加装备、秘籍没登记，这条就红
func _sources() -> void:
	XState.current = _state(_weak()[0])
	var ids := {}
	var add := func(id: int, src: String) -> void:
		if id > 1:
			ids[id] = ids.get(id, []) + [src]
	for t in [["Weapons", "weapon"], ["Armors", "armor"]]:
		for r in XDB.table(t[0]):
			if r is Dictionary and str(r.get("name", "")) != "":
				var view: Dictionary = r.duplicate()
				view["kind"] = t[1]
				add.call(XBattler.replace_attack_of(XTianqiSkills.gear_view(view)), "%s:%d%s" % [t[1], r.id, r.name])
	for t in ["Skills", "States", "Classes", "Actors"]:
		for r in XDB.table(t):
			if r is Dictionary:
				add.call(XBattler.replace_attack_of(XDB.rec(t, int(r.id))), "%s:%d%s" % [t, r.id, r.get("name", "")])
	for k in XTianqiWeaponRework.ATTACKS:
		add.call(int(XTianqiWeaponRework.ATTACKS[k][0]), "自带:%d" % k)
	for id in XActor.TOJI_MAIN + [10238]:
		add.call(int(id), "写死")
	for id in [XTianqiFukong.FK_WING_SWEEP, XTianqiFukong.FK_RED_GLIDE, XTianqiFukong.FK_ALIEN_THRUSTS, XTianqiFukong.MM_FLYING_SPIKE, XTianqiFukong.MM_KING_SPIKE, XTusu.RETURN_SKILL]:
		add.call(int(id), "写死")
	var miss := ids.keys().filter(func(x): return not L.registered(int(x)))
	miss.sort()
	if OS.get_cmdline_user_args().has("--dump"):
		for id in ids:
			var r: Dictionary = XDB.rec("Skills", int(id))
			print("SRC|%s" % JSON.stringify({"id": id, "name": r.get("name", ""), "scope": r.get("scope"), "n": r.get("yepEffects"), "type": r.damage.type, "tq": XTianqiSkills.spec(int(id)).get("damage"), "reg": L.registered(int(id)), "src": ids[id]}))
	_check("sources.all_registered", ids.size() > 80 and miss.is_empty(), {"n": ids.size(), "miss": miss})


## 尸山血海：血月三件穿齐才多两段（合计 2 倍），多打的下才打 50%；没穿齐是 1 倍，打满
func _xueyue() -> void:
	var id: int = _weak()[0]
	var s := _state(id)
	XState.current = s
	var a: XActor = s.actor(id)
	var keep := a.equips.duplicate()
	_dress(s, a, "", ["lianji"])
	a.equips[0] = XGear.create("weapon", 1105, s)
	var wear := func(ids: Array) -> Array:
		for x in [1568, 1569, 1570]:
			a.equips[a.equip_slots().find(int(XDB.rec("Armors", x).etypeId))] = XGear.create("armor", x, s) if ids.has(x) else null
		a.param_mark_dirty()
		var lg := _fight(s, 95)
		var sk := a.attack_skill()
		var tail: Array = L.plan(lg, a, sk, XBattleLogic.attack_repeats(a, sk, 1)).tail
		return [int(sk.id), tail, _hits(lg, a, lg.act(a, _plain(a), lg.enemies[0]), 995).size()]
	var part: Array = wear.call([1568, 1569])
	var full: Array = wear.call([1568, 1569, 1570])
	_check("xueyue.partial_full_rate", part[0] == 995 and part[1] == [1.0] and part[2] == 4, part)
	_check("xueyue.set_half", full[0] == 995 and full[1] == [0.5] and full[2] == 8, full)
	for i in keep.size():
		a.equips[i] = keep[i]
	a.param_mark_dirty()


## 符文破晓：替换过的普攻压成每个敌人一段、1 倍（物攻魔攻取高）再 ×60%；1 号普攻不变
func _dawn() -> void:
	var made := []
	var run := func(on: bool, atk: int, id: int = _weak()[0]) -> Array:
		var s := _state(id)
		XState.current = s
		var a: XActor = s.actor(id)
		L.DAWN_ONE = on
		_dress(s, a, "", ["lianji"])
		if made.is_empty():  # 属性是随机掷的，几场共用一把
			made.append(XGear.create("weapon", 9, s))
		var w: Dictionary = made[0].duplicate(true)
		w["runewords"] = [15]
		w["runewordName"] = "破晓"
		w["_rw_clean"] = true
		s.register_gear(w)
		a.equips[0] = w
		if atk > 0:
			a.learn_skill(atk)
		a.refresh_passive()
		a.param_mark_dirty()
		var lg := _fight(s, 91)
		var hits := _hits(lg, a, lg.act(a, a.attack_skill(), lg.enemies[0]), a.attack_skill_id())  # 只数普攻，不数随后追加的别的招
		var used := a.attack_skill_id()
		if atk > 0:
			a.forget_skill(atk)
		L.DAWN_ONE = true
		return [used, lg.alive(lg.enemies).size(), hits]
	run.call(true, 0)  # 新档第一场的开战状态和后面不同，先空打一场
	var plain: Array = run.call(true, 0)
	var plain_off: Array = run.call(false, 0)
	_check("dawn.plain_same", plain[2].size() == plain[1] and plain[2] == plain_off[2], [plain, plain_off])
	var on: Array = run.call(true, 6144)
	var off: Array = run.call(false, 6144)
	_check("dawn.book_one_hit_each", on[0] == 3931 and on[2].size() == on[1] and on[1] >= 2, on)
	_check("dawn.book_no_triple", not on[2].is_empty() and not off[2].is_empty() and on[2][0][1] < off[2][0][1] * 0.5, [on, off])
	var many: Array = run.call(true, 0, 106)
	var many_off: Array = run.call(false, 0, 106)
	_check("dawn.multi_segment_to_one", many[0] == 7222 and many[2].size() == many[1] and many_off[2].size() > many_off[1], [many, many_off])


## 打队友、打自己的替换普攻不多打：悦耳 4442、能量修补 2250、石中剑 849
func _friendly() -> void:
	var id: int = _weak()[0]
	var s := _state(id)
	XState.current = s
	var a: XActor = s.actor(id)
	for wid in [1748, 1390, 1044]:
		_dress(s, a, "", ["lianji"])
		a.equips[0] = XGear.create("weapon", wid, s)
		a.param_mark_dirty()
		var sk := a.attack_skill()
		_check("friendly.%d" % wid, int(sk.id) > 1 and int(sk.scope) >= 7 and not L.lianji_adds(a, sk) and XBattleLogic.attack_repeats(a, sk, 1) == 1 + int(a.attack_times_add()), [sk.id, sk.scope, XBattleLogic.attack_repeats(a, sk, 1)])


# ---- 小A 复核三条 P2 ----

## 连击的说明按现在生效的普攻折算：和 rate_of(attack_skill_id) 同一个数
func _replaced_desc() -> void:
	var id: int = _weak()[0]
	var s := _state(id)
	var a: XActor = s.actor(id)
	var text := func(p: String) -> String: return "主动普攻的攻击次数 +1，多出的一击造成 %s%% 伤害" % p
	# 技能表里那一条（玩家看到的）也要跟着变
	var shown := func() -> String:
		for sk in a.skills():
			if str(sk.get("note", "")).contains("daofa:lianji"):
				return str(sk.note)
		return ""
	var look := func(name: String, want: int, pct: String) -> void:
		XState.current = s
		_check("p2.desc." + name, L.replaced_id(a) == want and a.attack_skill_id() == want and L.lianji_text(a) == text.call(pct) and shown.call().contains("造成 %s%% 伤害" % pct), [want, L.replaced_id(a), a.attack_skill_id(), L.lianji_text(a), shown.call().left(120)])
	_dress(s, a, "", ["lianji"])
	look.call("plain", a.attack_skill_id(), "100")
	for b in [[6144, 3931], [6183, 6181]]:
		a.learn_skill(b[0])
		look.call("book%d" % b[0], b[1], "10")
		a.forget_skill(b[0])
	a.equips[1] = XGear.template("armor", 4541)
	a.read_touch()
	look.call("offhand", 7313, "10")
	a.equips[0] = XGear.template("weapon", 1376)
	a.read_touch()
	look.call("covered_by_main", 1969, "100")
	# 秘籍排在装备后面，被主手盖住
	a.learn_skill(6144)
	look.call("book_covered", 1969, "100")
	a.equips[0] = null
	a.equips[1] = null
	a.forget_skill(6144)
	a.read_touch()
	# 状态给的排最前：天虎令·烈风爆影，加上去和拿掉说明都要跟着换
	shown.call()
	a.add_state(1335)
	look.call("state", 7508, "25")
	a.remove_state(1335)
	look.call("state_gone", a.attack_skill_id(), "100")
	# 全部弱者：说明用的号和实际生效的一致
	var bad := []
	var n := 0
	for x in _weak().slice(0, 12) + [70, 13, 4, XSukuna.ACTOR, 181, 180, XRaven.ACTOR]:
		var s2 := _state(int(x))
		XState.current = s2
		var o: XActor = s2.actor(int(x))
		if o == null:
			continue
		n += 1
		if L.replaced_id(o) != o.attack_skill_id():
			bad.append([x, L.replaced_id(o), o.attack_skill_id()])
	_check("p2.desc.same_id_all", bad.is_empty() and n >= 15, [n, bad])
	var t0 := Time.get_ticks_usec()
	XState.current = s
	for i in 200:
		L.lianji_text(a)
	print("CASES=text_us %.1f" % ((Time.get_ticks_usec() - t0) / 200.0))


## 甚尔的钥匙串、雷火弹：同一下，整套提高 5% 和 100% 打出来一样；主动那一下照旧提高
func _relic_toji() -> void:
	var s := _state(XToji.ACTOR)
	var a: XActor = s.actor(XToji.ACTOR)
	_dress(s, a, "", ["lianji"])
	var slot := a.equip_slots().find(int(XTianqiRewards.make_item("relic", "war", 0, false).etypeId))
	var was = a.equips[slot]
	for line in ["war", "death"]:
		var it := XTianqiRewards.make_item("relic", line, 0, false)
		s.register_gear(it)
		a.equips[slot] = it
		a.refresh_passive()
		a.read_touch()
		var run := func(pct: int) -> Array:
			L._d().actors["171"].extra_pct = pct
			XActor.skills_touch()  # 说明里有这个数，改表要通知
			var lg := _fight(s, 91)
			var out := []
			for i in 40:
				lg.turn = i + 1
				# 行动收尾之后调，行动帧已经弹出
				out.append_array(_hits(lg, a, XTianqiRewards.after_action(lg, a, XDB.rec("Skills", 311)), a.attack_skill_id()))
			var est := lg._damage_value(a, a.attack_skill(), lg.enemies[0], false)
			L._d().actors["171"].extra_pct = 5
			XActor.skills_touch()
			return [out, est]
		run.call(5)
		var x: Array = run.call(5)
		var y: Array = run.call(100)
		_check("p2.relic.%s" % line, not x[0].is_empty() and x[0].size() == y[0].size() and range(x[0].size()).all(func(i): return x[0][i][1] == y[0][i][1]), [x[0].size(), x[0].slice(0, 3), y[0].slice(0, 3)])
		_check("p2.relic.%s_estimate_kept" % line, absf(y[1] / x[1] - 2.0 / 1.05) < 0.02, [x[1], y[1]])
	a.equips[slot] = was
	a.refresh_passive()
	a.read_touch()


## 芙空异化路「翼刃连刺」：自带 3 段（脉动 5 段）算一整套，连击、指虎各多打一整套；关开关回到按段数截
func _thrusts() -> void:
	XTianqiPlaceholders.unlock_override = {181: true}  # 没开放的占位角色当停用角色，招打出去没有伤害
	var s := _state(181)
	var a: XActor = s.actor(181)
	XState.current = s
	a.change_level(80)
	XTianqiFukong.set_fukong_route(a, "alien")
	var id := XTianqiFukong.FK_ALIEN_THRUSTS
	var shot := func(key: String, daofa: Array, pulse: bool) -> Array:
		_dress(s, a, key, daofa)
		var lg := _fight(s, 95)
		if a.state_ids.has(1):
			lg._state_remove(a, 1)  # 他刚入队时是倒下的（同 xiyou_tianqi_fukong_k3）
		a.hp = a.mhp
		a.cooldowns.clear()
		a.state_ids.erase(XTianqiFukongAlien.ST_PULSE)  # 上一次留下的
		if pulse:
			a.add_state(XTianqiFukongAlien.ST_PULSE)
			a.read_touch()
		var sk := _plain(a)
		var h := _hits(lg, a, lg.act(a, sk, lg.enemies[0]), id).filter(func(x): return x[0] == 0)
		var e := L.effective(lg, a, sk, float(XBattleLogic.attack_repeats(a, sk, 1)))
		return [h, e, a.attack_skill_id(), XTianqiFukongAlien.is_pulse(a)]
	shot.call("", [], false)
	var disc := L.rate_of(a, {"id": id})
	var own := maxi(0, floori(a.attack_times_add()))  # 自带攻次也是多打整套
	for pulse in [false, true]:
		var tag := "pulse" if pulse else "normal"
		var set_n := 5 if pulse else 3
		var got := []
		for c in [["", []], ["", ["lianji"]], ["zhihu", []], ["zhihu", ["lianji"]]]:
			got.append(shot.call(c[0], c[1], pulse))
		var counts := got.map(func(x): return x[0].size())
		var base := set_n * (1 + own)
		_check("p2.thrusts.%s_counts" % tag, got.all(func(x): return x[2] == id and x[3] == pulse) and counts == [base, base + set_n, base + set_n, base + 2 * set_n], [counts, own, a.mhp, a.state_ids])
		var est := got.map(func(x): return snappedf(x[1], 0.001))
		_check("p2.thrusts.%s_estimate" % tag, est == [base, base + set_n * disc, base + set_n * disc, base + 2 * set_n * disc].map(func(v): return snappedf(float(v), 0.001)), [est, disc])
	L.WHOLE_SET = false
	var off := [shot.call("zhihu", ["lianji"], false)[0].size(), shot.call("zhihu", ["lianji"], true)[0].size()]
	L.WHOLE_SET = true
	_check("p2.thrusts.switch_off", off == [4, 5], off)
	XState.current = s
	XTianqiFukong.set_fukong_route(a, "base")
	XTianqiPlaceholders.unlock_override = {}


func _west() -> void:
	var s := XState.new()
	XState.current = s
	s.add_actor(4)
	var a: XActor = s.actor(4)
	XZhenqi.data(a).daofa["lianji"] = 1
	a.refresh_passive()
	var sk := a.attack_skill()
	_check("west.untouched", not L.on() and L.attack_add(a, sk) == a.attack_times_add() and L.plan(null, a, sk, 3) == {"times": 3, "tail": []} \
		and L.damage_ops(sk, a, null).is_empty() and L.mastery(sk, a, 1.0, 9.0) == 9.0 and L.effective(null, a, sk, 3.0) == 3.0)
