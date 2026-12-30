extends Node
## 【cc·T993】敌人统一线「生效层」专项（默认关）
## 1. 关着：不标记、不读表；同种子两遍一致。T993_DUMP=<文件> 时把启封、西游两档逐场逐回合的状态写出来，拿去和 main 的同一份比（逐字节）
## 2. 开着（假表）：各类怪血、攻、魔攻、双防和表逐位相等；没有一层旧补丁再乘（逐层用 反向验证.py 改坏来证明咬得住）
## 3. 没写进表的怪、骑士、excluded 场照旧；西游档开着也一样
## 4. 隐藏位、变身、复活；百分比回血、按攻魔算的回血比例不变
## 5. 改招四级优先、pending_fields、条件段均分、打自己的招改向（结算＋动画）、余波整招一次、雷劫、固定扣血、不致死、估伤同一份、选招评分
## 7. 返修1：四线异化逐种（打出三列：写入值、异化后、解除后）、资源整招扣一次、战斗图鉴照场上那只
## 6. 长期规则：闪暴反、状态抗性、自带状态、成长封顶在标记前后一样
const L := preload("res://modes/xiyou/core/tianqi_enemy_line.gd")
const R := preload("res://modes/xiyou/core/tianqi_resist.gd")
const TestEnv := preload("res://tests/xiyou_test_env.gd")
const TROOPS := [4, 22, 52, 53, 69, 174, 458, 466, 469, 10, 14, 30, 60, 115, 116, 373, 447, 661, 695, 824]
const DUMP_TROOPS := [4, 69, 458, 10, 14, 115, 373, 447, 661, 824]
const ALIEN_TROOP := 24  # 普通敌群、三只不同的怪
const LINEUP := [1, 2, 8, 9, 10]

var results: Array = []
var _side := -1.0


class Rec extends XBattleLogic:
	var hits := []
	func execute_hp_damage(u: XBattler, t: XBattler, value: float, drain: bool, item := {}) -> float:
		hits.append([u, t, value])
		return super(u, t, value, drain, item)


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _near(a: float, b: float, eps := 1e-6) -> bool:
	return absf(a - b) <= eps * maxf(1.0, absf(b))


func _state(tianqi := true) -> XState:
	XState.SEED_PIN.pin(993)  # 新局的存档种子（元素牌组、掉落都从它派生）钉住
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", LINEUP)
		XTianqi.take_pending()
		for id in LINEUP:
			XTianqi._joining = true
			s.add_actor(int(id))
			XTianqi._joining = false
	else:
		s = XState.new_game(3, 1, [8, 9, 10])
	var legacy := XTianqi.legacy_of("jianxian") if tianqi else 3
	for i in range(1, 9):
		s.flags["DCultyL%d" % i] = i == legacy
	s.map_id = 67 if tianqi else 4  # 牛马关，固定按 30 层算（floor_by.maps），普通敌群才有层号
	s.random_master = "9930000000000001"
	XState.current = s
	for id in s.party:
		s.actor(int(id)).change_level_mv(60)
		s.actor(int(id)).recover_all()
	return s


func _fight(s: XState, troop: int, strong := -1) -> Rec:
	XState.current = s
	seed(993)
	var lg := Rec.new()
	lg.level_roll = 0.0
	lg.setup(troop, s, XBattleRandom.create("t993"))
	if strong >= 0:
		for e in lg.enemies:
			e.boss_strong_count = strong
	return lg


func _snap(lg) -> Array:
	return (lg.enemies + lg.actors).map(func(b): return [range(8).map(func(i): return b.param(i)), b.hp, b.mp, b.tp, b.state_ids.duplicate()])


func _dump() -> String:
	var out := []
	for tq in [true, false]:
		for troop in DUMP_TROOPS:
			var s := _state(tq)
			s.map_id = 4
			var lg := _fight(s, troop)
			var rows := [_snap(lg)]
			for n in 8:
				if lg.is_over():
					break
				lg.run_turn({})
				rows.append(_snap(lg))
			out.append([tq, troop, lg.hits.map(func(h): return h[2]), rows])
			XZhenqi.battle = {}
	return JSON.stringify(out, "", true, true)


## 照这一场的怪造假表：数字各不相同，都和旧链路的数对不上。变身后的号另给一行
func _targets(lg, s: XState) -> Dictionary:
	var fi := L.floor_info(lg, s)
	var rows := {}
	for i in lg.enemies.size():
		rows["%d:%d" % [i, lg.enemies[i].enemy_id]] = _row(i)
	return {"jianxian": {str(fi.floor): {str(lg.troop_id): rows}}}


func _row(i: int) -> Dictionary:
	return {"mhp": 1234567 + i * 1001, "atk": 4321 + i * 11, "mat": 3210 + i * 7, "def": 234 + i, "mdf": 345 + i, "agi": 111 + i}


func _tab(t: Dictionary) -> void:
	L.table()["targets"] = t


func _off() -> void:
	L.APPLY_ENABLED = false
	_tab({})


## 开着打一场（表照这一场现造）
func _on_fight(s: XState, troop: int) -> Rec:
	_off()
	_tab(_targets(_fight(s, troop), s))
	L.APPLY_ENABLED = true
	return _fight(s, troop)


func _params_ok(lg, e: XEnemy, row: Dictionary) -> Array:
	var al := L.alien_mod(lg, e)
	var hp := float(row.mhp)
	if int(al.get("hp", 100)) > 0:
		hp = floorf(hp * int(al.get("hp", 100)) / 100.0)
	var k := e.boss_attribute_rate()
	var want := [hp, row.atk, row.def, row.mat, row.mdf, row.agi].map(func(v): return roundf(float(v) * k))
	var got := [0, 2, 3, 4, 5, 6].map(func(i): return e.param(i))
	return [got == want and e.hp == e.mhp, got, want, e.hp]


func _values(s: XState) -> void:
	var seen := {}
	for troop in TROOPS:
		var plain := _fight(s, troop)
		_check("off.%d" % troop, plain.enemies.all(func(e): return e.foe_line.is_empty()) and L.last_apply.is_empty())
		var lg := _on_fight(s, troop)
		_check("on.%d.written" % troop, L.last_apply.get("written", []).size() == lg.enemies.size(), L.last_apply)
		for i in lg.enemies.size():
			var e: XEnemy = lg.enemies[i]
			var p: XEnemy = plain.enemies[i]
			var tag := "on.%d.%d:%d" % [troop, i, e.enemy_id]
			seen[e.enemy_id] = true
			var r := _params_ok(lg, e, _row(i))
			_check(tag + ".params", r[0], r.slice(1))
			var hr := XGuardianRework.harm_re(e, {"physical": 5e6, "magical": 5e6})
			_check(tag + ".no_flat_reduce", hr.values().all(func(v): return v == 0.0), hr)
			_check(tag + ".no_atk_scale", XGuardianRework.atk_scale(e) == 1.0 and e.output_scale == 1.0 and not R.needs_level(lg, e), [XGuardianRework.atk_scale(e), e.output_scale, p.output_scale])
			_check(tag + ".focus_1", float(XGuardianRework.focus(e).get("scale", 1.0)) == 1.0)
			# 长期规则：闪暴反、六围外的百分比、状态、状态抗性在写数前后一样
			_check(tag + ".rules_same", range(10).all(func(k): return e.xparam(k) == p.xparam(k) and e.sparam(k) == p.sparam(k)) and e.state_ids == p.state_ids, [e.state_ids, p.state_ids])
			# 出一手 100% 攻的招：只剩抗性
			if troop in [69, 458, 466, 10, 373]:
				_one_hit(lg, s, e, tag)
		XZhenqi.battle = {}
		_off()
	_check("on.kinds", seen.size() >= 20, seen.size())


func _one_hit(lg, s: XState, e: XEnemy, tag: String) -> void:
	XAlienBattle._logic_ref = weakref(lg)
	var a: XActor = s.actor(int(s.party[0]))
	var sk := {"id": 99993, "scope": 1, "hitType": 0, "stypeId": 1, "mpCost": 0, "tpCost": 0, "damage": {"type": 1, "elementId": 0, "critical": false, "variance": 0, "formula": "a.atk"}, "effects": [], "note": ""}
	var out: float = XDamage.calculate(sk, e, a, {"critical": false, "variance": false, "rawValue": e.atk}).value
	var marked := e.foe_line
	var base := R.base_of(R.current_floor(lg))
	# 我方自己那边的承伤（跟谁打无关）用一只没写数、关了找平的怪量一次（出伤倍率不在这一步）
	if _side < 0.0:
		_off()
		var plain := _fight(s, 10)
		XAlienBattle._logic_ref = weakref(plain)
		var m: XEnemy = plain.enemies[1]
		R.FOE_LEVEL = false
		var o: float = XDamage.calculate(sk, m, a, {"critical": false, "variance": false, "rawValue": 1e6}).value
		R.FOE_LEVEL = true
		_side = o / (1e6 * R.pass_rate(R.resist_of(a, 3), R.base_of(R.current_floor(plain))))
		L.APPLY_ENABLED = true
		XAlienBattle._logic_ref = weakref(lg)
	var want := e.atk * R.pass_rate(R.resist_of(a, 3), base) * _side
	_check(tag + ".hit_pure", _near(out, want, 0.002), [out, want, marked.tier, _side])


func _keep_old(s: XState) -> void:
	# 表里没这只：照旧
	var plain := _snap(_fight(s, 69))
	L.APPLY_ENABLED = true
	var lg := _fight(s, 69)
	_check("miss.same_as_off", _snap(lg) == plain and L.last_apply.missed == [[0, 72]], L.last_apply)
	# 缺必填一项
	var t := _targets(lg, s)
	t.jianxian["10"]["69"]["0:72"].erase("mdf")
	_tab(t)
	_check("miss.short_row", _snap(_fight(s, 69)) == plain)
	_off()
	# 半写半没写：14 号敌群只写第 0 只
	var p14 := _fight(s, 14)
	var t14 := _targets(p14, s)
	for f in t14.jianxian:
		t14.jianxian[f]["14"].erase("1:14")
		t14.jianxian[f]["14"].erase("2:14")
	_tab(t14)
	L.APPLY_ENABLED = true
	var m14 := _fight(s, 14)
	_check("mix.only_first", L.applied(m14.enemies[0]) and not L.applied(m14.enemies[1]) and _snap(m14).slice(1) == _snap(p14).slice(1))
	_off()
	# excluded 场（马老师切磋）
	s.map_id = 5
	var ma := _fight(s, 662)
	var mt := {"jianxian": {}}
	for f in range(1, 37):
		mt.jianxian[str(f)] = {"662": {}}
		for i in ma.enemies.size():
			mt.jianxian[str(f)]["662"]["%d:%d" % [i, ma.enemies[i].enemy_id]] = _row(i)
	_tab(mt)
	L.APPLY_ENABLED = true
	_check("excluded.same", _snap(_fight(s, 662)) == _snap(ma))
	s.map_id = 67
	_off()


func _bodies(s: XState) -> void:
	var lg := _on_fight(s, 824)
	_check("hidden.all", lg.enemies.any(func(e): return e.hidden) and lg.enemies.all(func(e): return L.applied(e)))
	# 超强者：首领每个 +20%，乘在表值外面
	var e: XEnemy = lg.enemies[0]
	e.boss_difficulty_boss = true
	e.boss_strong_count = 2
	e.param_mark_dirty()
	_check("boss.plus20", e.param(2) == roundf(_row(0).atk * 1.4), [e.param(2), _row(0).atk])
	# 变身：534 → 538
	lg = _on_fight(s, 466)
	e = lg.enemies[0]
	e.hp = 600000.0
	lg.enemy_transform(0, 538)
	var r := _params_ok(lg, e, _row(0))
	_check("form.keeps_row", e.enemy_id == 538 and r[1] == r[2] and e.hp == 600000.0, [r, e.hp])
	_check("form.no_old", XGuardianRework.atk_scale(e) == 1.0 and not R.needs_level(lg, e))
	var t: Dictionary = L.table().targets
	t.jianxian["30"]["466"]["0:538"] = _row(50)
	lg = _fight(s, 466)
	lg.enemy_transform(0, 538)
	r = _params_ok(lg, lg.enemies[0], _row(50))
	_check("form.own_row", r[1] == r[2], r)
	# 复活、强化层：同一个对象，数还是表的；强化照比例叠，降回来原样
	e = lg.enemies[0]
	e.buffs[2] = 1
	e.param_cells = []
	var up := e.param(2)
	_check("buff.on_top", up == roundf(_row(50).atk * e.param_buff_rate(2)) and up > _row(50).atk, [up, e.param_buff_rate(2)])
	e.buffs[2] = 0
	e.param_cells = []
	_check("buff.back", e.param(2) == float(_row(50).atk), e.param(2))
	e.hp = 0.0
	e.refresh_resources()
	e.hp = e.mhp
	_check("revive.same", e.mhp == float(_row(50).mhp) and L.applied(e), e.mhp)
	# 战斗里异化再长：add_param 按原底数加，照原比例叠到表值上
	var before := e.mhp
	var rate0: float = e.line_chain(0)
	e.add_param(0, e.param_base_unscaled(0))
	e.param_cells = []
	_check("alien.grow_ratio", _near(e.mhp / before, e.line_chain(0) / rate0, 1e-4) and e.mhp > before, [e.mhp, before])
	_off()


## 三类回血占最大生命的比例，写数前后一样：按魔攻算的技能（135）、状态脚本（按魔攻 224／260／1006）、按最大生命算的技能（8028）与脚本（566／577）。
## 敌群 69、458 带折算（T996 折过血、攻），661 没折，466 守层者重标过血，469 鸿钧是合成记录
func _heals(s: XState) -> void:
	for troop in [661, 69, 458, 466, 469]:
		var p := _heal_shares(_fight(s, troop))
		if troop == 69:
			_check("heal.folded_troop", p.fold == 2.0 and p.fw == 2.0, p)
		var lg := _on_fight(s, troop)
		var n := _heal_shares(lg)
		_check("heal.marked.%d" % troop, L.applied(lg.enemies[0]) and n.fold == 1.0, n)
		_check("heal.view_closed.%d" % troop, not L.legacy_view and lg.enemies[0].param(4) == roundf(float(_row(0).mat) * lg.enemies[0].boss_attribute_rate()))
		for k in p.v:
			_check("heal.%s.%d" % [k, troop], p.v[k] > 0.0 and absf(n.v[k] / p.v[k] - 1.0) < 0.01, [p, n])
		_off()


## 566、577 没写数的一边除掉 hp_dr：T996 那条把按生命上限算的脚本又乘了一遍折血倍数（现在没有敌人会用这两条，见交付单）
func _heal_shares(lg: Rec) -> Dictionary:
	# 换个号，避开按最大生命%的底数换算（abs_rescale.json），只剩公式本来那截；底数放大 1e15 倍免得取整成 1 点
	var by_mat := XDB.rec("Skills", 135).duplicate()
	by_mat["id"] = 99994
	var by_mhp: Dictionary = XDB.table("Skills")[8028].duplicate()  # 原表的 b.mhp×0.5，启封那份改写过
	by_mhp["id"] = 99995
	var e: XEnemy = lg.enemies[0]
	XAlienBattle._logic_ref = weakref(lg)
	var heal := func(it: Dictionary, k: float) -> float:
		return -float(XDamage.calculate(it, e, e, {"critical": false, "variance": false, "rawValue": XFormulaExecution.run_item(it, e, e, []).value * k}).value) / e.mhp
	var v := {"skill_mat": heal.call(by_mat, 1e15), "skill_mhp": heal.call(by_mhp, 1.0)}
	for id in [224, 260, 1006]:
		v["script_%d" % id] = XTianqiNoX6.program_hp({"state_id": id, "origin": e}, e, 1e15 * e.mat) / e.mhp
	for id in [566, 577]:
		v["script_%d" % id] = XTianqiNoX6.program_hp({"state_id": id, "origin": e}, e, 1e15 * e.mhp) / e.mhp / XTianqiOpeningFold.hp_dr_mult(e)
	return {"v": v, "fold": XTianqiOpeningFold.hp_dr_mult(e), "fw": XTianqiOpeningFold.folded_warehouse_rate(), "mhp": e.mhp}


## P2-2：心魔、鸿钧进线记的是守层者档，915 查得到守层者那一行（250）；骑士仍不进线
func _ref_tiers(s: XState) -> void:
	for gid in [192, 528]:
		var lg := _special(s, "xinmo", gid)
		var e: XEnemy = lg.enemies[0]
		_check("tier.xinmo.%d" % gid, L.applied(e) and str(e.horseman.rec._ref) == "xinmo" and str(e.foe_line.tier) == "guardian", e.foe_line.get("tier"))
		var row := L.skill_row(e, XDB.rec("Skills", 915))
		_check("tier.xinmo.%d.915" % gid, int(row.get("power_pct", 0)) == 250 and _near(L.formula(XDB.rec("Skills", 915), e, lg.actors[0]) * float(row.segments.count), float(e.mat if str(row.stat) == "mat" else e.atk) * 2.5 * float(row.target.get("group_pct", 100)) / 100.0, 1e-3), row)
	var hj := _special(s, "hongjun")
	var h: XEnemy = hj.enemies[0]
	_check("tier.hongjun", L.applied(h) and str(h.horseman.rec._ref) == "hongjun" and str(h.foe_line.tier) == "guardian", h.foe_line.get("tier"))
	XZhenqi.battle = {}
	_off()


## 特殊场的开法：心魔（闭关试炼，参照 gid 号守层者）、鸿钧、七印里副本、骑士；空＝普通开
func _open(s: XState, what: String, gid := 0) -> Rec:
	XZhenqi.battle = {}
	XTianqiSegAlien.ENABLED = false  # 不让按段异化随机挑一只，好对数
	s.flags.tianqi["line"] = "war" if what in ["hongjun", "knight", "qiyin"] else ""
	var lg: Rec
	match what:
		"xinmo":
			XZhenqi.pending_trial = {"actorId": int(s.party[0]), "target": 1, "ref": {"floor": XGuardianRework.floor_of(gid), "enemyId": gid, "scale": 1}, "kind": "心魔", "troopId": 901, "brand": true}
			lg = _fight(s, 901)
		"hongjun":
			XTianqiSummit.prepare_hongjun(s)
			lg = _fight(s, 469)
		"qiyin":
			XTianqiQiyinRule.prepare("bai", true)
			lg = _fight(s, 52)
		"knight":
			XTianqiHorsemen.prepare("war", s)
			lg = _fight(s, 30)
		_:
			lg = _fight(s, gid)
	s.flags.tianqi["line"] = ""
	XTianqiSegAlien.ENABLED = true
	return lg


## 先照没写数的样子造假表，再开着打
func _special(s: XState, what: String, gid := 0) -> Rec:
	_off()
	_tab(_targets(_open(s, what, gid), s))
	L.APPLY_ENABLED = true
	return _open(s, what, gid)


## 对账：1～34 层每 4 层一格，加深渊、里印、骑士、心魔、鸿钧。生命、攻击、承伤、回血各层只乘一次
func _ledger(s: XState) -> void:
	var list := range(1, 34, 4).map(func(f): return ["%d层" % f, "", XGuardianRework.TROOPS[f]])
	list.append_array([["深渊", "", 344], ["里白印", "qiyin", 0], ["骑士", "knight", 0], ["心魔", "xinmo", 528], ["鸿钧", "hongjun", 0]])
	for c in list:
		_off()
		var p := _open(s, c[1], c[2])
		var a := _probe(p)
		var lg := _special(s, c[1], c[2])
		var b := _probe(lg)
		var e: XEnemy = lg.enemies[0]
		var tag := "ledger." + str(c[0])
		if c[1] == "knight":  # 骑士不进线：开关开着也一个数不变
			_check(tag, not L.applied(e) and a == b, [a, b])
		else:
			var k := e.boss_attribute_rate()
			_check(tag + ".hp", L.applied(e) and b.hp == roundf(_row(0).mhp * k), [b.hp, _row(0).mhp, k])
			_check(tag + ".atk", b.atk == roundf(_row(0).atk * k) and b.mat == roundf(_row(0).mat * k) and b.out == 1.0 and b.flat == 0.0 and not R.needs_level(lg, e), b)
			_check(tag + ".tier", str(e.foe_line.tier) == {"": "guardian" if c[0] != "深渊" else "abyss", "qiyin": "outer"}.get(c[1], "guardian"), e.foe_line.tier)
			_check(tag + ".taken", b.pdr == a.pdr and b.pdr == b.pdr_own and b.harm == 0.0 and _near(b.hit, a.hit, 1e-4), [a, b])
			_check(tag + ".heal", b.heal.v.keys().all(func(n): return a.heal.v[n] > 0.0 and absf(b.heal.v[n] / a.heal.v[n] - 1.0) < 0.01) and b.heal.fold == 1.0, [a.heal, b.heal])
		print("T993_LEDGER|%s|%d:%d|%s|%s|%s" % [c[0], lg.troop_id, e.enemy_id, e.foe_line.get("tier", "不进线"), JSON.stringify(a), JSON.stringify(b)])
	XZhenqi.battle = {}
	_off()


## hit：我方一下 1e30 的底数打上去占多少（固定减伤可以忽略；再除掉抗性那截，只剩承伤率和 K，写数前后该一样）；pdr_own：只算自己的特性和状态，不含仓库倍率
func _probe(lg: Rec) -> Dictionary:
	var e: XEnemy = lg.enemies[0]
	XAlienBattle._logic_ref = weakref(lg)
	var sk := {"id": 99993, "scope": 1, "hitType": 0, "stypeId": 1, "mpCost": 0, "tpCost": 0, "damage": {"type": 1, "elementId": 0, "critical": false, "variance": 0, "formula": "a.atk"}, "effects": [], "note": ""}
	var r: Dictionary = XDamage.calculate(sk, lg.actors[0], e, {"critical": false, "variance": false, "rawValue": 1e30, "tianqi_logic": lg})
	var own := 1.0
	for t in e.traits_with_id(XBattler.TRAIT_SPARAM, 6):
		own *= float(t.value)
	return {"hp": e.mhp, "atk": e.atk, "mat": e.mat, "out": e.skill_scale(sk), "flat": XTianqiOpeningFold.flat_add(e, 1), "pdr": e.sparam(6), "pdr_own": own,
		"harm": XGuardianRework.harm_re(e, {"physical": 5e6, "magical": 5e6}).values().max(), "hit": XDamage.finish(r, sk, lg.actors[0], e) / 1e30 / R.pass_rate(R.resist_of(e, 3), R.base_of(R.current_floor(lg))), "heal": _heal_shares(lg)}


func _dir(over := {}) -> Dictionary:
	var r := {"kind": "direct", "role": "minor", "stat": "atk", "power_pct": 150, "target": {"scope": 1, "mode": "original", "group_pct": 100}, "side_effects": {"preserve_original": true}, "segments": {"mode": "equal", "count": 1}}
	r.merge(over, true)
	return r


func _use(over: Dictionary) -> void:
	var o := {"by_enemy": {}, "by_battle_grade": {}, "default": {}, "action_overrides": {}, "fallback": {"on_pending": "review_and_keep_original"}}
	o.merge(over, true)
	L._ovr = o


func _cast(lg: Rec, e: XEnemy, id: int, s: XState) -> Dictionary:
	for a in lg.actors:
		a.recover_all()
	lg.hits = []
	e.mp = e.mmp
	e.tp = 100.0
	lg.execute(e, XDB.rec("Skills", id), lg.actors[0], true)
	var n := {"foe": 0, "per": lg.actors.map(func(a): return lg.hits.filter(func(h): return h[1] == a).size())}
	n.foe = lg.hits.filter(func(h): return h[1] is XEnemy).size()
	return n


func _eval(lg) -> XBattleEval:
	return XBattleEval.new(lg, lg.enemies[0], lg.enemies, lg.actors)


func _skills(s: XState) -> void:
	var was = L._ovr
	_use({})
	var lg := _on_fight(s, 69)
	var e: XEnemy = lg.enemies[0]
	var a: XActor = lg.actors[0]
	var sk := XDB.rec("Skills", 1)
	# 四级优先
	var f := func() -> Variant:
		e.foe_line.rows = {}
		return L.formula(sk, e, a)
	_check("ovr.level4", f.call() == null)
	_use({"default": {"1": _dir({"power_pct": 110})}})
	_check("ovr.level3", _near(f.call(), e.atk * 1.1))
	_use({"default": {"1": _dir({"power_pct": 110})}, "by_battle_grade": {"guardian": {"1": _dir({"power_pct": 120})}, "minion": {"1": _dir({"power_pct": 999})}}})
	_check("ovr.level2", _near(f.call(), e.atk * 1.2))
	_use({"default": {"1": _dir({"power_pct": 110})}, "by_battle_grade": {"guardian": {"1": _dir({"power_pct": 120})}}, "by_enemy": {"72": {"1": _dir({"power_pct": 130})}}})
	_check("ovr.level1", _near(f.call(), e.atk * 1.3))
	_check("ovr.same_estimate", _near(_eval(lg).raw_value(e, a, sk), e.atk * 1.3) and _near(XFormulaExecution.run_item(sk, e, a, []).value, e.atk * 1.3) and _near(XDamage.eval_formula(sk, e, a, []), e.atk * 1.3))
	_check("ovr.skill_untouched", XDB.rec("Skills", 1).damage.formula == "a.atk * 4 - (0 * 2)")
	_check("ovr.actor_never", L.formula(sk, a, e) == null)
	# 待定：整行待定留原招、不往下落；pending_fields 只沿用列出的
	L.pending_reads = {}
	_use({"default": {"1": _dir()}, "by_enemy": {"72": {"1": {"kind": "pending"}}}})
	_check("pend.row", f.call() == null and int(L.pending_reads.get("72:1", 0)) > 0, L.pending_reads)
	_use({"default": {"1": _dir({"side_effects": {"lifesteal_cap": {"pct": null}}, "pending_fields": ["side_effects.lifesteal_cap.pct"]})}})
	L.pending_reads = {}
	_check("pend.field_rest_live", _near(f.call(), e.atk * 1.5) and L.steal_limit(e, sk, 1, 1e9) == 1e9 and L.pending_reads.has("72:1"))
	_use({"default": {"1": _dir({"pending_fields": ["power_pct"], "target": {"scope": 2, "mode": "override"}})}})
	_check("pend.power_keeps_formula", f.call() == null and int(L.cast_view(e, sk).scope) == 2)
	_use({"default": {"1": _dir({"needs_base_line": true})}})
	_check("pend.old_flag_ignored", _near(f.call(), e.atk * 1.5))
	# 吸血每回合上限
	_use({"default": {"1": _dir({"side_effects": {"lifesteal_cap": {"pct": 10}}})}})
	e.foe_line.rows = {}
	var cap := floorf(e.mhp * 0.1)
	_check("steal.cap", L.steal_limit(e, sk, 5, cap * 0.75) == cap * 0.75 and _near(L.steal_limit(e, sk, 5, cap), cap * 0.25) and L.steal_limit(e, sk, 5, 9.0) == 0.0 and L.steal_limit(e, sk, 6, cap * 3) == cap)
	# 群伤折扣、混合招、条件段按总段数均分
	_use({"default": {"1": _dir({"target": {"scope": 2, "mode": "original", "group_pct": 60}, "segments": {"count": 1, "conditional_extra_segments": {"extra_count": 2, "max_total_count": 3}}})}})
	_check("seg.max_total", _near(f.call(), e.atk * 1.5 * 0.6 / 3.0))
	_use({"default": {"1": _dir({"stat": "atk_mat", "power_pct": 100})}})
	var phi := e.atk / (e.atk + e.mat)
	_check("mix.atk_mat", _near(f.call(), e.atk * phi + e.mat * (1.0 - phi)) and _near(XDamage._mixed_weights(sk, e, a, [])[0], phi))
	# 斩杀线
	_use({"default": {"1": _dir({"modifier": {"target_hp_lte_pct": 30, "power_pct": 300}})}})
	a.hp = floorf(a.mhp * 0.2)
	_check("mod.low_hp", _near(f.call(), e.atk * 3.0))
	a.recover_all()
	# 打自己的招改向：263 单体＋全体余波；4332 随机 2＋余波整招一次；2428 改打目标；动画跟着改
	var fix := func(as_who: String, n: int) -> Dictionary: return _dir({"target": {"scope": 1, "mode": "original", "group_pct": 100, "seq_enemies_as": as_who, "mixed_tail_scope": 2, "mixed_tail_once_per_cast": true}, "segments": {"count": n}})
	_use({"default": {}})
	e.foe_line.rows = {}
	var raw := _cast(lg, e, 263, s)
	_check("seq.263_orig_hits_self", raw.foe >= 1, raw)
	_use({"default": {"263": fix.call("actors", 2), "4332": _dir({"target": {"scope": 4, "mode": "override", "group_pct": 60, "random_can_repeat": false, "seq_enemies_as": "actors", "mixed_tail_once_per_cast": true}, "segments": {"count": 2}}), "2428": fix.call("target", 1), "10015": fix.call("target", 10)}})
	e.foe_line.rows = {}
	var g := _cast(lg, e, 263, s)
	_check("seq.263", g.foe == 0 and g.per.max() == 2 and g.per.min() == 1, g)
	g = _cast(lg, e, 4332, s)
	var alive: int = g.per.size()
	_check("seq.4332_tail_once", g.foe == 0 and g.per.min() == 1 and g.per.reduce(func(x, y): return x + y, 0) == alive + 2, g)
	for n in 12:  # 随机 2 人不重复
		g = _cast(lg, e, 4332, s)
		if g.per.max() != 2 or g.per.count(2) != 2:
			break
	_check("seq.4332_no_repeat", g.per.max() == 2 and g.per.count(2) == 2, g)
	g = _cast(lg, e, 2428, s)
	_check("seq.2428", g.foe == 0 and g.per.reduce(func(x, y): return x + y, 0) == 3, g)
	var sq := XActionSequence.create(lg, e, XDB.rec("Skills", 10015), [a])
	sq.targets = [a]
	_check("seq.anim_follows", sq.visual_targets("enemies") == [a] and sq.make_targets("enemies") == [a] and sq.visual_targets("user") == [e], sq.visual_targets("enemies"))
	# 雷劫：每人整招只扣一次 10%；固定扣血去掉
	_use({"default": {"8079": _dir({"stat": "mat", "power_pct": 0, "hp": {"basis": "target_max_hp", "rate_pct": 10, "scope": 2, "once_per_cast": true}}), "8081": _dir({"power_pct": 0, "side_effects": {"strip_seq_fixed_hp": true}})}})
	e.foe_line.rows = {}
	_cast(lg, e, 8079, s)
	var lost: Array = lg.actors.map(func(x): return (x.mhp - x.hp) / x.mhp)
	_check("bolt.once", lost.all(func(x): return x > 0.09 and x < 0.11), lost)
	_cast(lg, e, 8079, s)
	_check("bolt.again_next_cast", lg.actors.all(func(x): return (x.mhp - x.hp) / x.mhp > 0.09))
	_cast(lg, e, 8081, s)
	_check("strip.fixed", a.mhp - a.hp < 100.0, a.mhp - a.hp)
	# 飞龙剑诀不变形
	_use({"default": {"2121": _dir({"side_effects": {"ignore_change_to": true}})}})
	e.foe_line.rows = {}
	_check("change_to.skip", is_same(lg.change_to(e, XDB.rec("Skills", 2121)), XDB.rec("Skills", 2121)))
	# 按当前生命%：不致死、直接照数、抽蓝抽体力
	_use({"default": {"4013": {"kind": "mechanic_hp", "hp": {"basis": "target_current_hp", "rate_pct": 30, "cap_per_target_cast_pct": 30, "nonlethal": true}, "side_effects": {"resource_drain": {"mp_max_pct": 20, "tp_max_pct": 20}}}, "977": {"kind": "mechanic_resource", "resource": {"mp_max_pct": 20, "tp_max_pct": 0}}}})
	e.foe_line.rows = {}
	e.foe_line.cast = {}
	var sk4013 := XDB.rec("Skills", 4013)
	var hp0 := a.hp
	var c1: float = XDamage.calculate(sk4013, e, a, {"critical": false, "variance": false}).value
	_check("mech_hp.estimate", _eval(lg).raw_value(e, a, sk4013) == floorf(hp0 * 0.3), _eval(lg).raw_value(e, a, sk4013))  # 带副作用的公式估伤原来一律当 0
	_check("mech_hp.30pct", c1 == floorf(hp0 * 0.3) and L.settled(sk4013, e), [c1, hp0])
	a.hp = 1.0
	_check("mech_hp.nonlethal", XDamage.calculate(sk4013, e, a, {"critical": false, "variance": false}).value == 0.0)
	a.recover_all()
	_check("mech_mp.20pct", _near(L.formula(XDB.rec("Skills", 977), e, a), floorf(a.mmp * 0.2)))
	# 消耗改写：喷火要 20 点体力，改成 0 以后没体力也能放、放完不扣
	var fire := XDB.rec("Skills", 1902)
	_use({})
	e.foe_line.rows = {}
	e.tp = 0.0
	var before_cost: Dictionary = lg.skill_cost(e, fire)
	_use({"by_enemy": {"72": {"1902": _dir({"cost_override": {"tp": 0}})}}})
	e.foe_line.rows = {}
	_check("cost.override", int(before_cost.tp) == 20 and int(lg.skill_cost(e, fire).tp) == 0 and lg.skill_cost(e, fire).mp == before_cost.mp and lg.can_use(e, fire), [before_cost, lg.skill_cost(e, fire)])
	# 选招评分
	_use({"action_overrides": {"72": {"ratings": {"500": {"orig_rating": -1, "new_rating": 1}}}}})
	_check("act.orig_mismatch_keeps", L.actions(e).map(func(x): return x.rating) == e.data().actions.map(func(x): return x.rating))
	var orig := 0
	for x in e.data().actions:
		if int(x.skillId) == 500:
			orig = int(x.rating)
	e.foe_line.acts = {}
	_use({"action_overrides": {"72": {"ratings": {"500": {"orig_rating": orig, "new_rating": 1}}}}})
	_check("act.rating", L.actions(e).any(func(x): return int(x.skillId) == 500 and int(x.rating) == 1) and e.data().actions.all(func(x): return int(x.skillId) != 500 or int(x.rating) == orig))
	L._ovr = was
	_real_table(lg)
	_off()
	_real_casts(s)


## 仓里那张表实放三招（T994 核查点名）：恶·如来 4332、六耳猕猴 1902、圣劫使 8084，都在它们自己的敌群里
func _real_casts(s: XState) -> void:
	var troops := {}
	for id in [695, 825]:
		troops[int(XDB.rec("Troops", id).members[0].enemyId)] = id
	for t in range(1, 2100):  # 六耳猕猴（359）第一个出场的敌群
		if troops.has(359):
			break
		if XDB.rec("Troops", t).get("members", []).any(func(m): return int(m.enemyId) == 359):
			troops[359] = t
	var lg := _on_fight(s, troops[814])
	var e: XEnemy = lg.enemies[0]
	_check("real.4332.who", e.enemy_id == 814 and L.applied(e), e.enemy_id)
	var ok := true
	var g := {}
	for n in 12:
		g = _cast(lg, e, 4332, s)
		ok = ok and g.foe == 0 and g.per.count(2) == 2 and g.per.count(1) == g.per.size() - 2
	_check("real.4332.cast", ok and g.per.size() >= 3, g)
	_off()
	lg = _on_fight(s, troops[359])
	e = lg.enemies.filter(func(x): return x.enemy_id == 359)[0]
	for a in lg.actors:
		a.recover_all()
	e.tp = 0.0
	lg.hits = []
	var fire := XDB.rec("Skills", 1902)
	var can: bool = lg.can_use(e, fire)
	lg.execute(e, fire, lg.actors[0])
	_check("real.1902.cast", can and e.tp == 0.0 and lg.hits.any(func(h): return h[1] is XActor and h[2] > 0.0), [can, e.tp, lg.hits.size()])
	_check("real.359.rating", L.actions(e).any(func(x): return int(x.skillId) == 1902 and int(x.rating) == 3), L.actions(e))
	_off()
	lg = _on_fight(s, troops[935])
	e = lg.enemies[0]
	g = _cast(lg, e, 8084, s)
	var hit: Array = lg.hits.filter(func(h): return h[1] is XActor)
	var rest: Array = lg.actors.filter(func(a): return not hit.any(func(h): return h[1] == a))
	_check("real.8084.cast", e.enemy_id == 935 and hit.size() == 1 and rest.size() == lg.actors.size() - 1 and rest.all(func(a): return absf((a.mhp - a.hp) / a.mhp - 0.1) < 0.01), [e.enemy_id, g, lg.actors.map(func(a): return [a.hp, a.mhp])])
	var who: XActor = hit[0][1]
	_check("real.8084.target", who.mhp - who.hp > floorf(who.mhp * 0.1) and who.mhp - who.hp <= floorf(who.mhp * 0.1) + hit[0][2] + 1.0, [who.hp, who.mhp, hit[0][2]])
	_off()


## 仓里那张改招表整张读一遍：每一行都读得动；算得出的是正常数，算不出的只能是待定、保留
func _real_table(lg) -> void:
	var e: XEnemy = lg.enemies[0]
	var a: XActor = lg.actors[0]
	var bad := []
	var n := 0
	var o := L.overrides()
	var secs: Array = o.by_enemy.values() + o.by_battle_grade.values() + [o.default]
	for sec in secs:
		for id in sec:
			var row = sec[id]
			var sk := XDB.rec("Skills", int(id))
			if not row is Dictionary or sk.is_empty():
				continue
			n += 1
			e.foe_line.rows = {"%d:%d" % [e.enemy_id, int(id)]: row}
			e.foe_line.cast = {}
			var v = L.formula(sk, e, a)
			var must: bool = str(row.kind) != "keep" and str(row.kind) != "pending" and L.field(row, L.MAIN_FIELD[row.kind]) != null
			if (v != null) != must or (v != null and (is_nan(v) or is_inf(v))):
				bad.append([id, v])
			L.cast_view(e, sk)
			L.cost(e, sk, {"mp": 0, "tp": 0})
	e.foe_line.rows = {}
	_check("real_table", n > 800 and bad.is_empty(), [n, bad.slice(0, 8)])


func _book(s: XState) -> void:
	var id := 72
	var old: float = XEnemyBookPage.new_enemy(id).mhp
	var lg := _on_fight(s, 69)
	var pg := XEnemyBookPage.new()
	pg.setup_battle(lg.enemies)
	var c := XEnemyBookPage.new_enemy(id)
	c.param_cache_on = true
	lg.enemies[0].add_param(2, lg.enemies[0].plain_base(2))
	lg.enemies[0].add_param(0, lg.enemies[0].plain_base(0))
	lg.enemies[0].param_refresh()
	L.book_line(c, lg.enemies[0])
	_check("book.cached", c.param(2) == float(_row(0).atk) * 2.0 and c.mhp == lg.enemies[0].mhp and c.mhp > float(_row(0).mhp) * 1.5 and c.hp == c.mhp, [c.param(2), c.mhp, lg.enemies[0].mhp])
	lg.enemies[0].add_param(2, -lg.enemies[0].plain_base(2))
	lg.enemies[0].add_param(0, -lg.enemies[0].plain_base(0))
	lg.enemies[0].param_refresh()
	var twin := XEnemyBookPage.new_enemy(id)
	var two := XEnemyBookPage.new()
	two.setup_battle([lg.enemies[0], twin])
	_check("book.twin_first", two._live[id] == lg.enemies[0] and two.ids == [id])
	two.free()
	_check("book.battle", pg.enemy(id).mhp == float(_row(0).mhp) and pg.enemy(id).atk == float(_row(0).atk), pg.enemy(id).mhp)
	pg.free()
	pg = XEnemyBookPage.new()
	_check("book.hall", pg.enemy(id).mhp == float(_row(0).mhp), pg.enemy(id).mhp)
	pg.free()
	_off()
	pg = XEnemyBookPage.new()
	_check("book.off", pg.enemy(id).mhp == old)
	pg.free()


## 四线每一种异化：第 0 只异化、第 1 只同伴照常。写入值＝表；异化后＝异化自己的比例叠在表上；解除后＝异化怪倒下，同伴回到表值
func _aliens(s: XState) -> void:
	var lines := {"war": [XTianqiWarAlien, XTianqiWarLine], "famine": [XTianqiFamineAlien, XTianqiFamineLine], "plague": [XTianqiPlagueAlien, XTianqiPlagueLine], "death": [XTianqiDeathAlien, XTianqiDeathLine]}
	for ln in lines:
		var mod = lines[ln][0]
		for kind in mod.data().kinds:
			for tier in mod.data().tiers:
				_alien_one(s, ln, mod, str(kind), str(tier))


## 六围按 [血, 攻, 防, 魔攻, 魔防, 敏]
func _six(e: XEnemy) -> Array:
	e.param_mark_dirty()
	e.param_refresh()  # 开战后能力值有缓存，等 refresh 才换
	return [0, 2, 3, 4, 5, 6].map(func(i): return e.param(i))


func _times(row: Dictionary, k: Array) -> Array:
	var v := [row.mhp, row.atk, row.def, row.mat, row.mdf, row.agi]
	return range(6).map(func(i): return floorf(v[i] * k[i]) if i == 0 else roundf(v[i] * k[i]))


func _same(got: Array, want: Array) -> bool:
	return range(got.size()).all(func(i): return absf(got[i] - want[i]) <= 1.0)


## 按开场的真顺序装：异化模块先改 param_plus，再写数
func _alien_fight(s: XState, mod, kind: String, tier: String, from := 0) -> Rec:
	_off()
	s.flags.tianqi["line"] = ""  # 建队时不选线，免得按段异化自己先抽一只
	var lg := _fight(s, ALIEN_TROOP)
	for e in lg.enemies:
		e.boss_strong_count = 0
	var t := _targets(lg, s)
	s.flags.tianqi["line"] = {XTianqiWarAlien: "war", XTianqiFamineAlien: "famine", XTianqiPlagueAlien: "plague", XTianqiDeathAlien: "death"}[mod]
	if from > 0:
		mod.apply(lg, s, "t993", [{"enemy": lg.enemies[0], "tier": tier, "kind": kind, "stats_from": from}])
	else:
		mod.apply(lg, s, "t993", [{"enemy": lg.enemies[0], "tier": tier, "kind": kind}])
	_tab(t)
	L.APPLY_ENABLED = true
	L.apply_battle(lg, s)
	return lg


func _alien_one(s: XState, ln: String, mod, kind: String, tier: String) -> void:
	var lg := _alien_fight(s, mod, kind, tier)
	var tag := "alien.%s.%s.%s" % [ln, kind, tier]
	var e: XEnemy = lg.enemies[0]
	var mate: XEnemy = lg.enemies[1]
	if not mod.is_alien(lg, e) or not L.applied(e) or not L.applied(mate):
		_check(tag, false, "没异化或没写上")
		return
	var ti: Dictionary = mod.tier_info(tier)
	var ki: Dictionary = mod.kind_info(kind)
	var idx := int(ti.idx)
	var k := [float(ti.hp), 1.0, 1.0, 1.0, 1.0, 1.0]
	var mk := [1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
	match kind:
		"berserk":
			k = k.map(func(v): return v * float(ki.mult[idx]))
			k[0] = roundi(k[0] * 100.0) / 100.0  # 血的异化倍率按整数%（alien_mod）：侵染 1.25×1.5 ＝ 188%
		"commander":
			mk = [1.0] + range(5).map(func(_i): return 1.0 + float(ki.buff[idx]))
			k = [k[0]] + mk.slice(1)
		"taunt":
			k = [k[0], 1.0 - float(ki.self_atk_down), 1.0 + float(ki.def_up[idx]), 1.0 - float(ki.self_atk_down), 1.0 + float(ki.def_up[idx]), 1.0]
	var on := _six(e)
	var mate_on := _six(mate)
	_check(tag + ".on", _same(on, _times(_row(0), k)) and e.hp == e.mhp, [on, _times(_row(0), k)])
	_check(tag + ".mate_on", _same(mate_on, _times(_row(1), mk)), [mate_on, _times(_row(1), mk)])
	# 战斗图鉴：和场上那只一样
	var pg := XEnemyBookPage.new()
	pg.setup_battle([e])
	_check(tag + ".book", _six(pg.enemy(e.enemy_id)) == on, [_six(pg.enemy(e.enemy_id)), on])
	pg.free()
	if kind == "berserk":  # 化形起每挨一下 +5% 表攻
		var a0 := on[1] as float
		mod.hp_damage(lg, lg.actors[0], e, 100.0)
		var step := float(_row(0).atk) * float(ki.rage_per_hit) if idx >= 2 else 0.0
		_check(tag + ".rage", absf(_six(e)[1] - a0 - step) <= 1.0, [a0, _six(e)[1], step])
	if kind == "reaper":  # 每倒一个我方，攻防 +up 表值
		lg.actors[0].hp = 0.0
		lg.actors[0].refresh_resources()
		mod._scan_deaths(lg)
		var up := 1.0 + float(ki.up[idx])
		_check(tag + ".reap", _same(_six(e), _times(_row(0), [k[0], up, up, up, up, 1.0])), _six(e))
		lg.actors[0].recover_all()
	e.hp = 0.0
	e.refresh_resources()
	if ln == "war":
		mod._apply_commander(lg, mod.fight(lg))
	var after := _six(mate)
	_check(tag + ".mate_off", _same(after, _times(_row(1), [1.0, 1.0, 1.0, 1.0, 1.0, 1.0])), after)
	print("T993_ALIEN|%s|%s|%s|%s|%s|%s|%s|%s" % [ln, ki.name, ti.name, _times(_row(0), [1.0, 1.0, 1.0, 1.0, 1.0, 1.0]), on, _times(_row(1), [1.0, 1.0, 1.0, 1.0, 1.0, 1.0]), mate_on, after])
	_off()


func _alien_more(s: XState) -> void:
	# 死亡线借别的怪的数值：写入值照表，不按借来的比例歪
	var lg := _alien_fight(s, XTianqiDeathAlien, "double", "shigu", 72)
	_check("alien.borrow", _same(_six(lg.enemies[0]), _times(_row(0), [1.5, 1.0, 1.0, 1.0, 1.0, 1.0])), _six(lg.enemies[0]))
	# 号令官在时同伴变身，再倒下：比例跟过去，收回后正好是表值；换过号以后收尸人照新号的底数涨
	lg = _alien_fight(s, XTianqiWarAlien, "commander", "zhongyan")
	var mate: XEnemy = lg.enemies[1]
	lg.enemy_transform(1, 538)
	var on := _six(mate)
	lg.enemies[0].hp = 0.0
	lg.enemies[0].refresh_resources()
	XTianqiWarAlien._apply_commander(lg, XTianqiWarAlien.fight(lg))
	_check("alien.form.commander", _same(on, _times(_row(1), [1.0, 1.5, 1.5, 1.5, 1.5, 1.5])) and _same(_six(mate), _times(_row(1), [1.0, 1.0, 1.0, 1.0, 1.0, 1.0])), [on, _six(mate)])
	# 变身前没写、变身后有一行：异化的加减照样叠、照样收得回
	_off()
	s.flags.tianqi["line"] = ""
	lg = _fight(s, ALIEN_TROOP)
	s.flags.tianqi["line"] = "war"
	var fi := str(L.floor_info(lg, s).floor)
	XTianqiWarAlien.apply(lg, s, "t993", [{"enemy": lg.enemies[0], "tier": "zhongyan", "kind": "commander"}])
	_tab({"jianxian": {fi: {str(ALIEN_TROOP): {"1:538": _row(1)}}}})
	L.APPLY_ENABLED = true
	L.apply_battle(lg, s)
	mate = lg.enemies[1]
	mate.boss_strong_count = 0
	lg.enemy_transform(1, 538)
	on = _six(mate)
	lg.enemies[0].hp = 0.0
	lg.enemies[0].refresh_resources()
	XTianqiWarAlien._apply_commander(lg, XTianqiWarAlien.fight(lg))
	_check("alien.form.first_row", L.applied(mate) and mate.hp == mate.mhp and _same(on, _times(_row(1), [1.0, 1.5, 1.5, 1.5, 1.5, 1.5])) and _same(_six(mate), _times(_row(1), [1.0, 1.0, 1.0, 1.0, 1.0, 1.0])), [on, _six(mate)])
	lg = _alien_fight(s, XTianqiDeathAlien, "reaper", "zhongyan")
	lg.enemy_transform(0, 538)
	lg.actors[0].hp = 0.0
	lg.actors[0].refresh_resources()
	XTianqiDeathAlien._scan_deaths(lg)
	lg.enemies[0].boss_strong_count = 0
	_check("alien.form.reaper", _same(_six(lg.enemies[0]).slice(1), _times(_row(0), [3.0, 1.5, 1.5, 1.5, 1.5, 1.0]).slice(1)), _six(lg.enemies[0]))
	lg.actors[0].recover_all()
	s.flags.tianqi["line"] = ""
	# 守层者变成不在首领表的号（534→538）：图鉴照样带超强者 +20%
	lg = _on_fight(s, 466)
	var e: XEnemy = lg.enemies[0]
	e.boss_strong_count = 2
	lg.enemy_transform(0, 538)
	var pg := XEnemyBookPage.new()
	pg.setup_battle(lg.enemies)
	_check("book.form_boss", e.boss_difficulty_boss and e.mhp > float(_row(0).mhp) * 1.39 and _six(pg.enemy(538)) == _six(e), [_six(pg.enemy(538)), _six(e)])
	pg.free()
	_off()


## 死亡线真实开场（prepare 之后走 BattleLogic.setup）：敌群 291 三只都借 31 号的数值，只有第 0 只异化
func _omen(s: XState, rows := {}) -> Rec:
	_off()
	s.flags.tianqi["line"] = "death"
	XTianqiDeathAlien.prepare("omen", s)
	var t := _targets(_fight(s, 291), s)
	if not rows.is_empty():
		for f in t.jianxian:
			t.jianxian[f]["291"] = rows
	_tab(t)
	L.APPLY_ENABLED = true
	XTianqiDeathAlien.prepare("omen", s)
	var lg := _fight(s, 291)
	for e in lg.enemies:
		e.boss_strong_count = 0
	return lg


func _omen_ok(tag: String, lg: Rec, rate := [1.25, 1.0, 1.0]) -> void:
	_check(tag + ".borrowed", lg.enemies.size() == 3 and XTianqiDeathAlien.is_alien(lg, lg.enemies[0]) and lg.enemies.all(func(e): return e.plain_base(2) == 80.0 and e.param_base_unscaled(2) == 355.0))
	for i in 3:
		var e: XEnemy = lg.enemies[i]
		var want := _times(_row(i), [rate[i], 1.0, 1.0, 1.0, 1.0, 1.0])
		_check("%s.%d" % [tag, i], L.applied(e) and _same(_six(e), want) and e.hp == e.mhp, [_six(e), want])


func _borrowed(s: XState) -> void:
	_omen_ok("omen", _omen(s))
	# 变身：沿用原行；另有一行；头一次变没有表、再变才有
	var lg := _omen(s)
	lg.enemy_transform(1, 54)
	var e: XEnemy = lg.enemies[1]
	_check("omen.form.keep", _same(_six(e), _times(_row(1), [1.0, 1.0, 1.0, 1.0, 1.0, 1.0])) and e.plain_base(2) == e.param_base_unscaled(2) and e.foe_line.heal_k > 0.0 and e.line_chain(0) > 0.0, [_six(e), e.foe_line.heal_k, e.line_chain(0)])
	# 战斗里血长过一倍再变身：倍数带过去
	lg = _omen(s)
	e = lg.enemies[1]
	e.add_param(0, e.plain_base(0))
	lg.enemy_transform(1, 54)
	_check("omen.form.hp_growth", _same(_six(e), _times(_row(1), [2.0, 1.0, 1.0, 1.0, 1.0, 1.0])), _six(e))
	lg = _omen(s, {"1:54": _row(7), "2:55": _row(8)})
	_check("omen.form.unwritten", not L.applied(lg.enemies[1]) and lg.enemies[1].param_base_unscaled(2) == 355.0)
	lg.enemy_transform(1, 54)
	_check("omen.form.own", L.applied(lg.enemies[1]) and _same(_six(lg.enemies[1]), _times(_row(7), [1.0, 1.0, 1.0, 1.0, 1.0, 1.0])), _six(lg.enemies[1]))
	lg.enemy_transform(2, 53)
	_check("omen.form.twice_off", not L.applied(lg.enemies[2]))
	lg.enemy_transform(2, 55)
	_check("omen.form.twice", L.applied(lg.enemies[2]) and _same(_six(lg.enemies[2]), _times(_row(8), [1.0, 1.0, 1.0, 1.0, 1.0, 1.0])), _six(lg.enemies[2]))
	# 存读后再开同一场
	var back := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	XState.current = back
	_check("omen.reload.state", XTianqi.active(back) and L._dkey(back) == "jianxian")
	_omen_ok("omen.reload", _omen(back))
	XState.current = s
	# 号令官在：没写过的同伴连变两次才有表，比例不歪、收得回；隐藏的后来才出现也一样
	_off()
	s.flags.tianqi["line"] = ""
	lg = _fight(s, ALIEN_TROOP)
	var fi := str(L.floor_info(lg, s).floor)
	s.flags.tianqi["line"] = "war"
	XTianqiWarAlien.apply(lg, s, "t993", [{"enemy": lg.enemies[0], "tier": "zhongyan", "kind": "commander"}])
	_tab({"jianxian": {fi: {str(ALIEN_TROOP): {"1:538": _row(1)}}}})
	L.APPLY_ENABLED = true
	L.apply_battle(lg, s)
	lg.enemy_transform(1, 54)
	lg.enemy_transform(1, 538)
	_commander_ends("late.twice", lg, lg.enemies[1], _row(1))
	_off()
	s.flags.tianqi["line"] = ""
	lg = _fight(s, 824)
	var t := _targets(lg, s)
	s.flags.tianqi["line"] = "war"
	XTianqiWarAlien.apply(lg, s, "t993", [{"enemy": lg.enemies[0], "tier": "zhongyan", "kind": "commander"}])
	_tab(t)
	L.APPLY_ENABLED = true
	L.apply_battle(lg, s)
	var hid := range(lg.enemies.size()).filter(func(i): return lg.enemies[i].hidden)
	lg.enemy_appear(hid[0])
	XTianqiWarAlien._apply_commander(lg, XTianqiWarAlien.fight(lg))
	_commander_ends("late.appear", lg, lg.enemies[hid[0]], _row(hid[0]))
	# 异化之后、写数之前整份记录又换掉（七印、心魔那种合成记录）：比例照异化时的算
	_off()
	s.flags.tianqi["line"] = ""
	lg = _fight(s, ALIEN_TROOP)
	t = _targets(lg, s)
	s.flags.tianqi["line"] = "war"
	XTianqiWarAlien.apply(lg, s, "t993", [{"enemy": lg.enemies[0], "tier": "zhongyan", "kind": "commander"}])
	var rec: Dictionary = lg.enemies[1].data().duplicate(true)
	rec.params = rec.params.map(func(v): return v * 3)
	rec["_ref"] = "qiyin"
	lg.enemies[1].horseman = {"rec": rec, "knight": false}
	_tab(t)
	L.APPLY_ENABLED = true
	L.apply_battle(lg, s)
	_commander_ends("late.rec", lg, lg.enemies[1], _row(1))
	s.flags.tianqi["line"] = ""
	_off()


## 终焉号令官在场 +50%，倒下后正好回到写入值
func _commander_ends(tag: String, lg: Rec, mate: XEnemy, row: Dictionary) -> void:
	for e in lg.enemies:
		e.boss_strong_count = 0
	var on := _six(mate)
	lg.enemies[0].hp = 0.0
	lg.enemies[0].refresh_resources()
	XTianqiWarAlien._apply_commander(lg, XTianqiWarAlien.fight(lg))
	var off := _six(mate)
	_check(tag, L.applied(mate) and _same(on, _times(row, [1.0, 1.5, 1.5, 1.5, 1.5, 1.5])) and _same(off, _times(row, [1.0, 1.0, 1.0, 1.0, 1.0, 1.0])), [on, off, row])


## 同一次施放多次选中同一个人：血、蓝、体力都按整招一次；换一次施放重新算
func _once(s: XState) -> void:
	var lg := _on_fight(s, 69)
	var e: XEnemy = lg.enemies[0]
	var a: XActor = lg.actors[0]
	for id in [857, 4013, 5557, 10542, 10543, 10550, 500, 550, 853, 977, 4012, 4152]:
		var sk := XDB.rec("Skills", id)
		var row := L.skill_row(e, sk)
		var res: bool = str(row.kind) == "mechanic_resource"
		var dr: Dictionary = row.get("side_effects", {}).get("resource_drain", {})
		var ok := true
		var seen := []
		for cast in 2:
			lg.actors.map(func(x): x.recover_all())
			a.tp = a.max_tp()
			L.cast_view(e, sk)
			var rc := XResourceContext.new()
			var v := [L.formula(sk, e, a), L.formula(sk, e, a, true, rc), L.formula(sk, e, a, true, rc), L.formula(sk, e, a, true, rc)]
			var want := floorf(a.mmp * row.resource.mp_max_pct / 100.0) if res else floorf(a.mhp * row.hp.rate_pct / 100.0)
			ok = ok and v == [want, want, 0.0, 0.0] and a.mp == a.mmp - floorf(a.mmp * float(dr.get("mp_max_pct", 0)) / 100.0) and a.tp == a.max_tp() - floorf(a.max_tp() * float(dr.get("tp_max_pct", 0)) / 100.0)
			seen.append([v, a.mp, a.mmp, a.tp, a.max_tp()])
		_check("once.%d" % id, ok, seen)
	# 实放：4012、4013 随机 3 下可重复，放到有人连中为止，每人最多扣一次
	for id in [857, 4012, 4013]:
		var twice := 0
		var bad := []
		for n in 30:
			e.foe_line.cast = {}
			var g := _cast(lg, e, id, s)
			for i in lg.actors.size():
				var x: XActor = lg.actors[i]
				twice += int(int(g.per[i]) > 1)
				if x.mp < x.mmp - floorf(x.mmp * 0.2) - 1.0 or (id != 4012 and x.hp < x.mhp - floorf(x.mhp * 0.3) - 1.0):
					bad.append([n, i, g.per[i], x.mp, x.mmp, x.hp, x.mhp])
		_check("once.cast.%d" % id, bad.is_empty() and (twice > 0 or id == 4012), [twice, bad.slice(0, 4)])
	_off()


func _xiyou() -> void:
	var s := _state(false)
	var p := _snap(_fight(s, 69))
	var t := {"": {}, "jianxian": {}}
	for f in range(1, 37):
		t[""][str(f)] = {"69": {"0:72": _row(0)}}
		t.jianxian[str(f)] = {"69": {"0:72": _row(0)}}
	_tab(t)
	L.APPLY_ENABLED = true
	var lg := _fight(s, 69)
	_check("xiyou.on_same", _snap(lg) == p and not L.applied(lg.enemies[0]) and L.last_apply.is_empty())
	_off()


func _run() -> void:
	TestEnv.isolate("t993_%d" % OS.get_process_id())
	XMessageBox.auto = true
	MVInterpreter.fixed_random = 0.5
	XEnemy.force_roll = 100.0
	var path := OS.get_environment("T993_DUMP")
	if path != "":
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(_dump())
		f.close()
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit(0)
		return
	_check("default_off", not L.APPLY_ENABLED and L.table().get("targets") == {})
	var s := _state()
	_values(s)
	_keep_old(s)
	_bodies(s)
	_heals(s)
	_ref_tiers(s)
	_ledger(s)
	_skills(s)
	_book(s)
	_aliens(s)
	_alien_more(s)
	_borrowed(s)
	_once(s)
	_xiyou()
	L.reload()
	XEnemy.force_roll = -1.0
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", str(r.detail).left(600))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
