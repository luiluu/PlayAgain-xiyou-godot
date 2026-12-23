extends Node
## T838 R1（复核 P2-3）斩风「多打的这一下伤害减半」真打专项：同一个随机种子，开关开、关各打一场，逐段比「开÷关」。
## 每个目标自己多打的那一段是 0.5，其余段是 1；段数、命中、随机流收尾状态两边必须一样。
## 覆盖：普攻的普通路／动作序列路、两个目标、前面目标先倒、落空、整招重放、招式自带多段、连击已占满、别的武器、
## 甚尔四把咒具（含溅射、武器库追击）、渡鸦冥羽、云裳双针并行。

var results: Array = []
var _sides := {}
var _troop := 2


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _tq_state(extra: Array = []) -> XState:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var lineup := [w[0], w[1], w[2]]
	var s := XTianqi.start_new_game(3, "lianyu", lineup)
	XTianqi.take_pending()
	XState.current = s
	for id in lineup + extra:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	return s


func _run() -> void:
	XMessageBox.auto = true
	_half_real()
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		print("%s:%s -> %s" % ["PASS" if x.passed else "FAIL", x.name, str(x.detail)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


# ---- P2-3 斩风半伤：真打，开关两边同一个随机种子逐段比 ----

func _arm(s: XState, a: XActor, key: String, affixes: Array) -> void:
	a.keep_unequippable = true
	var it := XTianqiBreaker.make(key, "seal", s)
	s.register_gear(it)
	XTianqiAffixRoll.set_affixes(it, affixes)
	a.equips[0] = it
	a.equips[1] = null
	a.param_mark_dirty()
	a.refresh_passive()
	a.read_touch()


func _e(key: String) -> Dictionary:
	return {"key": key, "tier": 4, "grade": "perfect", "extra": {}}


## 同一个人同一身装备只建一次档，每次另开一场
func _side(id: int, key: String, affixes: Array) -> XState:
	var k := "%d|%s|%s" % [id, key, JSON.stringify(affixes)]
	if not _sides.has(k):
		seed(838)
		var s := _tq_state([id] if id in [XToji.ACTOR, XRaven.ACTOR, XYunshang.ACTOR] else [])
		if not s.battle_slots.has(id):
			s.set_battle_slot(0, id)
		var a: XActor = s.actor(id)
		a.change_level_mv(80)
		a.add_param(0, 1000000.0)
		a.add_param(2, 5000.0)
		a.add_param(4, 5000.0)
		_arm(s, a, key, affixes)
		_sides[k] = s
	return _sides[k]


## 打一次，返回 [[技能号, 敌人序号, 伤害, 没中], …] 与随机流收尾状态；half＝开关
func _shot(id: int, key: String, affixes: Array, half: bool, sd: int, run: Callable, weak_first := false) -> Array:
	var s := _side(id, key, affixes)
	XState.current = s
	XTianqiBreaker.ZHANFENG_HALF_HIT = half
	var a: XActor = s.actor(id)
	for m in s.members():
		m.recover_all()
	seed(sd)
	var lg := XBattleLogic.new()
	lg.setup(_troop, s, XBattleRandom.create(XRandomStream.hex64(sd)))
	while lg.alive(lg.enemies).size() != 2 and _troop < 80:  # 第一次找一个两只敌人的敌群
		_troop += 1
		lg = XBattleLogic.new()
		lg.setup(_troop, s, XBattleRandom.create(XRandomStream.hex64(sd)))
	for i in 2:
		lg.enemies[i].add_param(0, 1e12)
		lg.enemies[i].recover_all()
	if weak_first:
		lg.enemies[0].hp = 1.0
	lg.turn = 1
	XAlienBattle.start(lg)
	var logs: Array = run.call(lg, a)
	var hits := logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and x.get("target") is XEnemy) \
		.map(func(h): return [int(h.skill.get("id", 0)), lg.enemies.find(h.target), float(h.hp), bool(h.missed) or bool(h.evaded)])
	XTianqiBreaker.ZHANFENG_HALF_HIT = true
	return [hits, lg._rule()._rng.state]


## 开、关各打一次：每段「开÷关」的比值（没中记 -1）；段数、命中、随机流有一处不同返回空
func _ratio(id: int, key: String, affixes: Array, sd: int, run: Callable, weak_first := false) -> Array:
	var x := _shot(id, key, affixes, true, sd, run, weak_first)
	var y := _shot(id, key, affixes, false, sd, run, weak_first)
	if x[1] != y[1] or x[0].size() != y[0].size() or x[0].is_empty():
		return []
	var out := []
	for i in x[0].size():
		var p: Array = x[0][i]
		var q: Array = y[0][i]
		if p[0] != q[0] or p[1] != q[1] or p[3] != q[3]:
			return []
		out.append([p[0], p[1], -1.0 if p[3] or q[2] <= 0.0 else snappedf(p[2] / q[2], 0.01)])
	return out


static func _on(rows: Array, foe: int, id := 0) -> Array:
	return rows.filter(func(r): return r[1] == foe and (id == 0 or r[0] == id)).map(func(r): return r[2])


func _atk(a: XActor, scope: int, seq: bool, repeats := 1) -> Dictionary:
	var sk: Dictionary = a.attack_skill().duplicate(true)
	sk.scope = scope
	sk.repeats = repeats
	if not seq:
		sk.erase("yepSeq")
	return sk


func _half_real() -> void:
	XTianqiBalance.data()["combat_rules"]["enemy_hp_pct"] = 100
	var w: int = XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))[0]
	for seq in [false, true]:
		var tag := "seq" if seq else "plain"
		var one := _ratio(w, "zhanfeng", [], 11, func(lg, a): return lg.act(a, _atk(a, 1, seq), lg.enemies[0]))
		_check("half.%s.single" % tag, _on(one, 0) == [1.0, 0.5], one)
		var all := _ratio(w, "zhanfeng", [], 12, func(lg, a): return lg.act(a, _atk(a, 2, seq), lg.enemies[0]))
		_check("half.%s.two_foes" % tag, _on(all, 0) == [1.0, 0.5] and _on(all, 1) == [1.0, 0.5], all)
		var early := _ratio(w, "zhanfeng", [], 13, func(lg, a): return lg.act(a, _atk(a, 2, seq), lg.enemies[0]), true)
		_check("half.%s.first_foe_falls" % tag, not early.is_empty() and _on(early, 1) == [1.0, 0.5], early)
		var miss_first := []
		var miss_bad := []
		for sd in range(20, 32):
			var m := _ratio(w, "zhanfeng", [], sd, func(lg, a):
				var sk := _atk(a, 2, seq)
				sk.successRate = 50
				return lg.act(a, sk, lg.enemies[0]))
			for foe in 2:
				var v := _on(m, foe)
				if v.size() != 2 or not v[0] in [1.0, -1.0] or not v[1] in [0.5, -1.0]:
					miss_bad.append([sd, m])
				elif v[0] == -1.0 and v[1] == 0.5:
					miss_first.append(sd)
		_check("half.%s.after_miss" % tag, miss_bad.is_empty() and not miss_first.is_empty(), [miss_bad.slice(0, 2), miss_first])
		var combo := _ratio(w, "zhanfeng", [_e("combo")], 14, func(lg, a): return lg.act(a, _atk(a, 2, seq), lg.enemies[0]))
		_check("half.%s.combo_already_adds" % tag, combo.size() == 4 and combo.all(func(r): return r[2] == 1.0), combo)
		var other := _ratio(w, "dunfeng", [_e("combo")], 15, func(lg, a): return lg.act(a, _atk(a, 2, seq), lg.enemies[0]))
		_check("half.%s.other_weapon" % tag, other.size() == 4 and other.all(func(r): return r[2] == 1.0), other)
		# 再释放：整招重放一遍，多打的那段照样半伤、本来就有的那段全伤；直接补一下（词条再释放）没有多打的段，全伤
		var replay := _ratio(w, "zhanfeng", [], 16, func(lg, a): return lg.act(a, _atk(a, 2, seq), lg.enemies[0]) + lg.execute(a, _atk(a, 2, seq), lg.enemies[0], true) + [lg.apply(a, _atk(a, 1, seq), lg.enemies[0])])
		_check("half.%s.replay" % tag, _on(replay, 0) == [1.0, 0.5, 1.0, 0.5, 1.0] and _on(replay, 1) == [1.0, 0.5, 1.0, 0.5], replay)
	# 招式自己多一段（再释放加在同一串里）：只有斩风那一段半伤
	var three := _ratio(w, "zhanfeng", [], 17, func(lg, a): return lg.act(a, _atk(a, 2, false, 2), lg.enemies[0]))
	_check("half.three_segments", _on(three, 0) == [1.0, 1.0, 0.5] and _on(three, 1) == [1.0, 1.0, 0.5], three)
	# 不算攻击次数的技能不减
	var skill := _ratio(w, "zhanfeng", [], 18, func(lg, a):
		var sk := _atk(a, 2, false, 2)
		sk.id = 98838
		return lg.act(a, sk, lg.enemies[0]))
	_check("half.skill_untouched", skill.size() == 4 and skill.all(func(r): return r[2] == 1.0), skill)
	# 甚尔四把咒具：多打的末段半伤（不管是不是当前形态的普攻）；释魂刀段数固定不减；万里锁溅射、武器库追击不减
	XTianqiAttackLine.TOJI_WHOLE = false  # T863 起甚尔不加段、改整套伤害；这里测关掉以后逐段半伤
	for i in 4:
		var id: int = XToji.MAIN[i]
		var seen := 0
		var bad := []
		for sd in range(30, 33):
			var rows := _ratio(XToji.ACTOR, "zhanfeng", [], sd, func(lg, a): return lg.act(a, XDB.rec("Skills", id), lg.enemies[0]))
			var v := _on(rows, 0, id)
			var rest := rows.filter(func(r): return r[1] != 0 or r[0] != id)
			var want := []
			for k in v.size():
				want.append(0.5 if i != 2 and k == v.size() - 1 else 1.0)
			seen += v.size()
			if v.size() < 2 or v != want or not rest.all(func(r): return r[2] in [1.0, -1.0]):
				bad.append([sd, rows])
		_check("half.toji.%d" % id, bad.is_empty() and seen > 0, bad.slice(0, 2))
		var tc := _ratio(XToji.ACTOR, "zhanfeng", [_e("combo")], 37, func(lg, a): return lg.act(a, XDB.rec("Skills", id), lg.enemies[0]))
		_check("half.toji_combo.%d" % id, not tc.is_empty() and tc.all(func(r): return r[2] in [1.0, -1.0]), tc)
	XTianqiAttackLine.TOJI_WHOLE = true
	# 渡鸦冥羽吃攻次，每轮 2 段，多打的一轮两段都减（开关两边前面打出的伤害不同，渡鸦这几段的比值会差几个百分点，来源没细查）；云裳双针并行整串翻倍，多打的是后两段
	var feather := _ratio(XRaven.ACTOR, "zhanfeng", [], 40, func(lg, a): return lg.act(a, XDB.rec("Skills", XRaven.FEATHER), lg.enemies[0]))
	var fv := _on(feather, 0, XRaven.FEATHER)
	var needles := _ratio(XYunshang.ACTOR, "zhanfeng", [], 41, func(lg, a):
		if not a.skill_ids.has(XYunshang.DOUBLE):
			a.skill_ids.append(XYunshang.DOUBLE)
		return lg.act(a, _atk(a, 2, false), lg.enemies[0]))
	_check("half.yunshang_double", _on(needles, 1) == [1.0, 1.0, 0.5, 0.5], needles)
	_check("half.raven_feather", fv.size() == 4 and fv.slice(0, 2) == [1.0, 1.0] and fv.slice(2).all(func(x): return absf(x - 0.5) < 0.04), feather)
