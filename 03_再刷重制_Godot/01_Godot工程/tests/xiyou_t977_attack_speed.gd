extends "res://tests/xiyou_tianqi_attack_line.gd"
## T977 攻击速度按百分比（D558）：整套＋尾击的段数和份额、装备池优先级表、固定一套的几种普攻、尾击守卫、17 把武器解放。
## 比伤害一律固定浮动、不暴击，看每段是第一段的几成。

const COMBO := {"key": "combo", "tier": 4, "grade": "perfect", "extra": {}}
const RECAST := {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}


## 掷骰全中的战斗：解放、再放、弓与冠、钥匙串都必出
class Lucky extends XBattleLogic:
	func _float(reason: String) -> float:
		var v := super(reason)
		return 0.0 if reason in ["unleash", "tianqi_affix_recast", "qiyin_repeat", "tq_relic_death"] else v


func _run() -> void:
	XTianqiSkillLevel.ENABLED = false
	XTianqiSkillAffix.ENABLED = false
	XTianqiSkillPeak.ENABLED = false
	XTianqiAttackLine.LEVEL = false
	XTianqiJinran.ENABLED = false  # 入队随机带的器灵会回 TP、回血，不定种子
	XMessageBox.auto = true
	XTianqiBalance.data()["combat_rules"]["enemy_hp_pct"] = 100
	var only: Array = Array(OS.get_cmdline_user_args()).filter(func(x): return x.begins_with("--only=")).map(func(x): return x.substr(7))
	for f in [_plans, _xiaoyao, _pool, _random, _toji_whole, _fixed_ones, _guards, _void_tail, _steal, _unleash, _panel]:
		if only.is_empty() or only[0].split(",").has(f.get_method()):
			f.call()
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		print("%s:%s -> %s" % ["PASS" if x.passed else "FAIL", x.name, str(x.detail).left(300)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


## 不浮动、不暴击、必中的普攻；segs＞0 时去掉序列、招内自带 segs 段
func _flat(a: XActor, segs := 0) -> Dictionary:
	var sk := a.attack_skill().duplicate(true)
	sk.damage.variance = 0
	sk.damage.critical = false
	sk.hitType = 0
	sk.successRate = 100
	if segs > 0:
		sk.erase("yepSeq")
		sk.repeats = segs
	return sk


## 每个目标各段是自己第一段的几成
func _shares(hits: Array) -> Dictionary:
	var out := {}
	var first := {}
	for h in hits:
		if not first.has(h[0]):
			first[h[0]] = maxf(1.0, h[1])
			out[h[0]] = []
		out[h[0]].append(snappedf(h[1] / first[h[0]], 0.01))
	return out


func _want(sets: int, tail: float, segs: int) -> Array:
	var out := []
	out.resize(sets * segs)
	out.fill(1.0)
	for i in (segs if tail > 0.0 else 0):
		out.append(tail)
	return out


# ---- 100、150、200、240、265、330、430：序列普攻一段、招内三段各打一次 ----

func _plans() -> void:
	var w: int = _weak()[0]
	for c in [[100, w, "", [], 4, [], 100], [150, w, "", ["lianji"], 3, [], 100], [200, w, "", ["lianji"], 4, [], 100],
			[240, 13, "dunfeng", ["lianji"], 4, [COMBO], 100], [265, 159, "zhanfeng", ["lianji"], 3, [], 100],
			[330, 159, "dunfeng", ["lianji"], 4, [COMBO], 100], [430, 47, "dunfeng", ["lianji"], 4, [COMBO], 130]]:
		var s := _state(int(c[1]))
		var a: XActor = s.actor(int(c[1]))
		L._d()["lianji_pct"] = int(c[6])  # 问天是 100 的 1.3 倍，直接写 130
		_dress(s, a, c[2], c[3], c[4], c[5])
		var v := L.speed(a, a.attack_skill())
		_check("plan.%d.speed" % c[0], v == int(c[0]) * 100, v)
		var tail := float(int(c[0]) % 100) / 100.0
		for segs in [0, 3]:
			var lg := _fight(s, 21)
			var sk := _flat(a, segs)
			var got := _shares(_hits(lg, a, lg.act(a, sk, lg.enemies[0]), int(sk.id)))
			_check("plan.%d.%d_seg" % [c[0], maxi(1, segs)], got.get(0, []) == _want(int(c[0]) / 100, tail, maxi(1, segs)), got)
			_check("plan.%d.%d_effective" % [c[0], maxi(1, segs)], is_equal_approx(L.effective(a, sk, 1.0), float(c[0]) / 100.0 * maxi(1, segs)), L.effective(a, sk, 1.0))
	L._d()["lianji_pct"] = 100


# ---- 李逍遥「万剑归宗·三段」走自己的合并结算：带外源份时也要逐段按比例 ----

func _xiaoyao() -> void:
	var s := _state(165)
	var a: XActor = s.actor(165)
	_dress(s, a, "", ["lianji"], 3)
	a.equips[0] = XGear.create("weapon", 78, s)  # 拿戮仙剑，普攻换成 10753
	a.refresh_passive()
	a.param_mark_dirty()
	a.read_touch()
	var lg := _fight(s, 24)
	var sk := _flat(a)
	var v := L.speed(a, sk)
	var got := _shares(_hits(lg, a, lg.act(a, sk, lg.enemies[0]), int(sk.id)))
	_check("xiaoyao.tail", int(sk.id) == 10753 and v % 10000 == 5000 and got[0].size() == 3 * (v / 10000 + 1) and got[0].filter(func(x): return x == 0.5).size() == 3, [sk.id, v, got])


# ---- 装备池：只兑现一份，按表从上往下 ----

func _pool() -> void:
	var s := _state(_weak()[0])
	var a: XActor = s.actor(_weak()[0])
	var red := {"kind": "weapon", "name": "t", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 1, "wtypeId": 2, "base": 1, "id": 1, "note": "", "meta": {}}
	XTianqiQiyinEffects.mark(red, {"kind": "weapon", "seal": "hong", "key": "fixture_red_school"})
	var bone := XGear.create("weapon", 1861, s)
	for c in [["zhanfeng", null, false, 50], ["zhanfeng", null, true, 100], ["zhihu", null, false, 100], ["zhihu", null, true, 100], ["dunfeng", null, true, 100],
			["", bone, false, 100], ["zhanfeng", bone, false, 100], ["", red, false, 100], ["zhanfeng", red, false, 100], ["zhihu", red, false, 100], ["dunfeng", red, true, 100], ["dunfeng", null, false, 0]]:
		_dress(s, a, c[0], [], 4, [COMBO] if c[2] else [])
		a.equips[1] = c[1]
		if is_same(c[1], bone):  # 数骨只认主手，斩风挪到副手
			a.equips[1] = a.equips[0]
			a.equips[0] = bone
		a.param_mark_dirty()
		a.refresh_passive()
		a.read_touch()
		var name := "%s%s%s" % [c[0], "+combo" if c[2] else "", "" if c[1] == null else "+red" if is_same(c[1], red) else "+bone"]
		_check("pool." + name, L.gear_pct(a) == int(c[3]), L.gear_pct(a))
	# 杀戮之骨：满额一份只在替换折扣里打一次折
	_dress(s, a, "")
	a.equips[0] = bone
	a.param_mark_dirty()
	a.refresh_passive()
	a.read_touch()
	_check("pool.bone_half_once", a.attack_skill_id() == 4722 and L.speed(a, a.attack_skill()) == 15000, [a.attack_skill_id(), L.speed(a, a.attack_skill())])
	# 红印：普攻一整套，技能不加段，逐套涨 5%、顶 15%
	_dress(s, a, "")
	a.equips[0] = red
	a.param_mark_dirty()
	a.read_touch()
	var lg := _fight(s, 22)
	_check("pool.red_attack", L.speed(a, a.attack_skill()) == 20000)
	_check("pool.red_skill", XTianqiQiyinEffects.repeats(lg, a, XDB.rec("Skills", 311), 1) == 1)
	XTianqiQiyinEffects.begin_action(lg, a, a.attack_skill())
	var ramp := []
	for i in 5:
		lg._seg_set = i
		var sum := 0.0
		for o in XTianqiQiyinEffects.damage_ops(a.attack_skill(), a, lg.enemies[0]):
			if str(o.field) == "finalAdd":
				sum += float(o.value)
		ramp.append(roundi(sum * 100.0))
	lg._seg_set = 0
	_check("pool.red_ramp", range(5).map(func(i): return ramp[i] - ramp[0]) == [0, 5, 10, 15, 15], ramp)


# ---- 随机三个目标：抽到的每一下各打满 2 套＋40% ----

func _random() -> void:
	var s := _state(13)
	var a: XActor = s.actor(13)
	_dress(s, a, "dunfeng", ["lianji"], 4, [COMBO])
	var lg := _fight(s, 23)
	var sk := _flat(a, 1)
	sk.scope = 5
	var hits := _hits(lg, a, lg.act(a, sk, lg.enemies[0]), int(sk.id))
	var full := 0.0
	for h in hits:
		full = maxf(full, h[1])
	var near := hits.map(func(h): return snappedf(h[1] / full, 0.05))
	_check("random.counts", hits.size() == 9 and near.filter(func(x): return x >= 0.75).size() == 6, [hits, near])


# ---- 甚尔：不加段，整套 +10%／+11.5% ----

func _toji_whole() -> void:
	var s := _state(XToji.ACTOR)
	var a: XActor = s.actor(XToji.ACTOR)
	var rows := []
	for c in [["", [], 100], ["zhihu", ["lianji"], 100], ["zhihu", ["lianji"], 130]]:
		L._d()["lianji_pct"] = int(c[2])
		_dress(s, a, c[0], c[1])
		var lg := _fight(s, 41)
		rows.append([snappedf(L.toji_mult(a), 0.0001), _hits(lg, a, lg.act(a, a.attack_skill(), lg.enemies[0]), a.attack_skill_id()).size()])
	L._d()["lianji_pct"] = 100
	_check("toji.mult", rows.map(func(r): return r[0]) == [1.0, 1.1, 1.115], rows)
	_check("toji.segments_same", rows[0][1] >= 5 and rows.all(func(r): return absi(r[1] - rows[0][1]) <= 1), rows)


# ---- 破晓、弓、提琴 ----

func _fixed_ones() -> void:
	var id: int = _weak()[0]
	var s := _state(id)
	var a: XActor = s.actor(id)
	_dress(s, a, "", ["lianji"])
	var w := XGear.create("weapon", 9, s)
	w["runewords"] = [15]
	w["runewordName"] = "破晓"
	w["_rw_clean"] = true
	XTianqiAffixRoll.set_affixes(w, [COMBO])
	s.register_gear(w)
	a.equips[0] = w
	a.refresh_passive()
	a.param_mark_dirty()
	_check("dawn.panel", L.speed_text(a) == "固定 1 次（破晓）" and L.speed(a, a.attack_skill()) == L.UNIT, L.speed_text(a))
	var lg := _fight(s, 51)
	var hits := _hits(lg, a, lg.act(a, a.attack_skill(), lg.enemies[0]), a.attack_skill_id())
	_check("dawn.one_each", hits.size() == lg.enemies.size() and L.speed(a, a.attack_skill()) == L.UNIT, hits)
	# 蛇发女妖之弓：全体，外源 8 折
	_dress(s, a, "", ["lianji"])
	a.equips[0] = XGear.create("weapon", 1123, s)
	XTianqiAffixRoll.set_affixes(a.equips[0], [])
	a.param_mark_dirty()
	a.refresh_passive()
	a.read_touch()
	lg = _fight(s, 52)
	var sk := _flat(a)
	var got := _shares(_hits(lg, a, lg.act(a, sk, lg.enemies[0]), int(sk.id)))
	_check("bow.180", int(sk.id) == 1278 and L.speed(a, sk) == 18000 and got.size() == lg.enemies.size() and got.values().all(func(x): return x == [1.0, 0.8]), got)
	# 优雅提琴：给队友，固定一份
	_dress(s, a, "", ["lianji"])
	a.equips[0] = XGear.create("weapon", 1748, s)
	a.param_mark_dirty()
	a.read_touch()
	var ally: XActor = s.members().filter(func(m): return not is_same(m, a))[0]
	lg = _fight(s, 53)
	var heals := lg.act(a, a.attack_skill(), ally).filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and int(x.skill.get("id", 0)) == 4442)
	_check("violin.one", L.speed(a, a.attack_skill()) == L.UNIT and heals.size() == 1, [L.speed(a, a.attack_skill()), heals.size()])


# ---- 尾击守卫 ----

func _guards() -> void:
	var id: int = _weak()[0]
	var s := _state(id)
	var a: XActor = s.actor(id)
	var run := func(realm: int) -> Dictionary:
		_dress(s, a, "", ["lianji"], realm)
		var lg := _fight(s, 61)
		var sk := _flat(a, 1)
		sk.effects = [{"code": 32, "dataId": 7, "value1": 5.0, "value2": 0.0}]
		sk.tpGain = 10
		a.tp = 0.0
		var e: XEnemy = lg.enemies[0]
		var n := _hits(lg, a, lg.act(a, sk, e), int(sk.id)).size()
		return {"n": n, "debuff": int(e.buffs[7]), "tp": a.tp, "hits": int(B._unit(lg, a).get("hits", 0))}
	var one: Dictionary = run.call(0)
	var half: Dictionary = run.call(3)
	var full: Dictionary = run.call(4)
	_check("guard.effects", half.n == 2 and full.n == 2 and half.debuff == -1 and full.debuff == -2, [one, half, full])
	_check("guard.tp_tail_none", half.tp == 10.0 and full.tp == 15.0, [half.tp, full.tp])  # D567：尾击不回，多打的整套回一半
	# 反击、攒段、战狂叠攻
	_dress(s, a, "zhanfeng", [])
	var lg := _fight(s, 62)
	var e: XEnemy = lg.enemies[0]
	lg.act(a, _flat(a, 1), e)
	_check("guard.zhanfeng_segments", int(B._unit(lg, a).hits) == 1, B._unit(lg, a).hits)
	var sk := _flat(a, 1)
	sk.hitType = 1
	lg._extra_seg = int(sk.id)
	var st := XDB.rec("States", 1642)
	var keep: Array = st.traits
	st.traits = [{"code": 22, "dataId": 6, "value": 5.0}]  # 必定反击
	e.state_ids.append(1642)
	e.param_mark_dirty()
	var back := {}
	for rate in [0.5, 1.0]:
		lg._extra_rate = rate
		var n := 0
		for i in 12:
			n += lg._invoke(a, sk, e).filter(func(x): return x is Dictionary and str(x.get("type", "")) == "counter").size()
		back[rate] = n
	_check("guard.no_counter", back[0.5] == 0 and back[1.0] > 0, back)
	st.traits = keep
	e.state_ids.erase(1642)
	lg._extra_seg = 0
	lg._extra_rate = 1.0


## 尾击折后不足 1 点：没有这一段，也不留记录
func _void_tail() -> void:
	var id: int = _weak()[0]
	var s := _state(id)
	var a: XActor = s.actor(id)
	L._d()["lianji_pct"] = 1
	_dress(s, a, "", ["lianji"])
	var lg := _fight(s, 71)
	var e: XEnemy = lg.enemies[0]
	var big := _hits(lg, a, lg.act(a, _flat(a, 1), e), 1)
	_check("void.big_kept", big.size() == 2, big)
	for i in [2, 4]:
		a.add_param(i, -1e9)
	a.param_mark_dirty()
	lg = _fight(s, 71)
	e = lg.enemies[0]
	var hp := e.hp
	var logs := lg.act(a, _flat(a, 1), e)
	var small := _hits(lg, a, logs, 1)
	_check("void.dropped", small.size() == 1 and small[0][1] < 50.0 and hp - e.hp == small[0][1], [small, hp - e.hp])
	for i in [2, 4]:
		a.add_param(i, 1e9)
	L._d()["lianji_pct"] = 100


## 吸血单段顶按份额收窄
func _steal() -> void:
	var id: int = _weak()[0]
	var s := _state(id)
	var a: XActor = s.actor(id)
	_dress(s, a, "dunfeng", ["lianji"], 3, [{"key": "lifesteal", "tier": 4, "grade": "perfect", "extra": {}}])
	var lg := _fight(s, 81)
	var sk := _flat(a, 1)
	var got := []
	for rate in [1.0, 0.5]:
		XTianqiAffixBattle.begin_action(lg, a, sk)
		lg._extra_hit = {"u": a, "t": lg.enemies[0], "id": 1, "rate": rate}
		a.hp = 1.0
		lg._steal_seg = {}
		XTianqiAffixBattle.after_apply(lg, a, sk, lg.enemies[0], {"hp": 1e12, "missed": false, "evaded": false})
		got.append(a.hp - 1.0)
		lg._extra_hit = {}
	_check("steal.cap_share", got[0] > 0.0 and absf(got[1] / got[0] - 0.5) < 0.01 and absf(got[0] / a.mhp - 0.1) < 0.01, [got, a.mhp])


# ---- 17 把武器解放：各点一次普攻 ----

func _unleash() -> void:
	var id: int = _weak()[0]
	var s := _state(id)
	var a: XActor = s.actor(id)
	var ids := []
	for w in XDB.table("Weapons"):
		if w is Dictionary and not XBattler._weapon_unleash_raw(w).is_empty():
			ids.append(int(w.id))
	_check("unleash.count", ids.size() == 17, ids)
	var slot := a.equip_slots().find(int(XTianqiRewards.make_item("relic", "death", 0, false).etypeId))
	var key_ring := XTianqiRewards.make_item("relic", "death", 0, false)
	s.register_gear(key_ring)
	a.add_param(1, 1e6)
	var fired := 0
	for wid in ids:
		_dress(s, a, "", ["lianji"])
		var it := XGear.create("weapon", wid, s)
		s.register_gear(it)
		XTianqiAffixRoll.set_affixes(it, [RECAST, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}])
		a.equips[0] = it
		a.equips[slot] = key_ring
		a.refresh_passive()
		a.param_mark_dirty()
		a.read_touch()
		var rows := []
		for direct in [false, true]:
			for m in s.members():
				m.recover_all()
				m.cooldowns.clear()
			seed(91)
			var lg := Lucky.new()
			lg.setup(_troop, s, XBattleRandom.create(XRandomStream.hex64(91)))
			for e in lg.enemies:
				e.add_param(0, 1e12)
				e.param_mark_dirty()
				e.recover_all()
				e.hp = e.mhp
			lg.turn = 1
			XAlienBattle.start(lg)
			a.tp = a.max_tp()
			var to := int(a.weapon_unleashes()[0][0]) if not a.weapon_unleashes().is_empty() else 0
			var cast: Dictionary = XDB.rec("Skills", to) if direct and to > 0 else a.attack_skill()
			var logs := lg.act(a, cast, lg.enemies[0])
			var acts := logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "action" and is_same(x.get("user"), a))
			var used := int(acts[0].skill.id) if not acts.is_empty() else 0
			var others := _hits(lg, a, logs).size() - _hits(lg, a, logs, used).size()
			rows.append([used, acts.size(), others, lg.unleashed(a), a.is_attack(XDB.rec("Skills", used)), a.weapon_unleashes()])
		var r: Array = rows[0]
		fired += 1 if r[3] else 0
		_check("unleash.%d" % wid, r[1] == 1 and r[2] == 0 and (r[3] or r[4]), rows)
		if r[3]:
			_check("unleash.%d.one_set" % wid, L.plan(a, XDB.rec("Skills", int(r[0])), 1) == {"times": 1, "tail": [], "rest": 0})
			if XTianqiAffixBattle.can_recast_skill(Lucky.new(), a, XDB.rec("Skills", int(r[0]))):
				_check("unleash.%d.direct_still_recasts" % wid, rows[1][1] >= 2, rows)
	_check("unleash.fired", fired == 10, fired)
	a.equips[slot] = null
	a.refresh_passive()


func _panel() -> void:
	var s := _state(159)
	var a: XActor = s.actor(159)
	_dress(s, a, "zhanfeng", ["lianji"], 3)
	_check("panel.265", L.speed_text(a) == "265%", L.speed_text(a))
	_dress(s, a, "", ["lianji"], 3)
	_check("panel.round", L.speed(a, a.attack_skill()) == 23250 and L.speed_text(a) == "233%", [L.speed(a, a.attack_skill()), L.speed_text(a)])
