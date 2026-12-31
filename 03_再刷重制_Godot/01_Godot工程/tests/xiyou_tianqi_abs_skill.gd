extends Node
## 【cc·T243】天启篇期四：技能公式里写死的固定回复底数（skill_fixed_heal）、固定吸取量（skill_fixed_drain）换成对象上限的整数百分比
## （abs_rescale.json；XTianqiBase.skill_formula，接在 XFormulaExecution.run_item）。
## 一、表：62＋11 行全是结构化的（{pct_of, pct, base} 或 {mode: raw, reason}），pct 是 1～100 的整数（附则 E），orig 等于库里的公式。
## 二、开着、天启篇存档：屏障术 1301（敌人自疗，3000000）＝ −⌊对象生命上限 × 100%⌋；治愈 8（200＋魔攻）只换 200 那一截；
##     折磨 897（吸生命 5000）、吞魔术 500（吸魔法 10000）按被吸的人的上限；raw 行、公式对不上表、物品同号照原值。
## 三、ABS_SKILL 关、总开关关、西游档：照原公式。同一输入跑两遍结果一样（不取随机数）。
## 五、R1 P1-1：经 lg.apply 实战，敌人屏障术 1301 自疗回满（普通敌 k＝1、带守层者缩血比 k 的都不再被 enemy_heal 的 1/6×k 二次缩小）；
##     3570 清心咒（450＋魔攻×1000）只有底数那一截不乘 enemy_heal，魔攻项照旧乘；ENEMY_HEAL_CAP 封顶敌人给敌人的回复百分比。
## 四、T240 复核 P3-2：判决（on_attack）、灰镰处决这两下打倒的敌人补记成行动者的致命一击（fu.lethal → fu_note 记进 kills）。

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _ids() -> Array:
	return XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))


func _logic(tianqi := true) -> XBattleLogic:
	var w := _ids()
	var lineup := [w[0], w[1], w[2], w[3], w[4]]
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
	for id in lineup:
		s.actor(id).change_level(81)
		s.actor(id).recover_all()
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	return lg


func _raw(lg: XBattleLogic, u, id: int, t) -> float:
	return lg._formula_raw(u, XDB.rec("Skills", id), t)


func _run() -> void:
	XMessageBox.auto = true
	seed(20261119)
	XTianqiBase.clear_cache()
	_table()
	var keep_cap := XTianqiBase.ENEMY_HEAL_CAP
	_check("cap.default_100", keep_cap == 100, keep_cap)  # T247（D229 乙）：改回 100
	_cap0()
	XTianqiBase.ENEMY_HEAL_CAP = 100
	_on()
	_off_paths()
	_real_heal()
	_split()
	_cap()
	_p3_2()
	_t247()
	XTianqiBase.ENEMY_HEAL_CAP = keep_cap
	XTianqiBase.PHASE4 = true
	XTianqiBase.ABS_SKILL = true
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _table() -> void:
	var rows: Array = XTianqiBase.abs_data().get("entries", []).filter(func(e): return e is Dictionary and str(e.get("kind", "")) in ["skill_fixed_heal", "skill_fixed_drain"])
	_check("table.rows", rows.filter(func(e): return e.kind == "skill_fixed_heal").size() == 62 and rows.filter(func(e): return e.kind == "skill_fixed_drain").size() == 11, rows.size())
	var bad := []
	for e in rows:
		var n = e.get("new")
		var dm: Dictionary = XDB.rec("Skills", int(e.id)).get("damage", {})
		if not n is Dictionary or str(dm.get("formulaGd", dm.get("formula", ""))) != str(e.orig):
			bad.append(e.id)
		elif str(n.get("mode", "")) != "raw" and not (float(n.pct) == floorf(float(n.pct)) and float(n.pct) >= 1.0 and float(n.pct) <= 100.0 and float(n.base) > 0.0 and str(n.pct_of) in ["mhp", "mmp"]):
			bad.append(e.id)
	_check("table.struct_int", bad.is_empty(), bad)
	var e1301 := XTianqiBase.abs_entry("skill_fixed_heal", 1301)
	_check("table.1301", not e1301.is_empty() and int(e1301.new.pct) == 1 and float(e1301.new.base) == 3000000.0 and str(e1301.new.pct_of) == "mhp", e1301)


func _on() -> void:
	XTianqiBase.PHASE4 = true
	XTianqiBase.ABS_SKILL = true
	XTianqiBase.clear_cache()
	var lg := _logic(true)
	_check("on.on", XTianqiBase.on())
	var e: XEnemy = lg.enemies[0]
	var a: XActor = lg.actors[0]
	var b: XActor = lg.actors[1]
	# 验收 3：屏障术 1301 敌人自疗，回量＝对象生命上限 × 表里百分比（T247：1301 取 1%）
	var pct := float(XTianqiBase.abs_entry("skill_fixed_heal", 1301).new.pct)
	var v1301 := _raw(lg, e, 1301, e)
	_check("on.1301", v1301 == -floorf(float(e.mhp) * pct / 100.0) and e.mhp > 0.0, [v1301, e.mhp, pct])
	_check("on.1301_not_orig", v1301 != -3000000.0 or e.mhp == 3000000.0, v1301)
	_check("on.1301_twice", _raw(lg, e, 1301, e) == v1301)
	# 治愈 8：200＋魔攻 → ⌊生命上限×3%⌋＋魔攻（只换底数）
	var on8 := _raw(lg, a, 8, b)
	XTianqiBase.ABS_SKILL = false
	var off8 := _raw(lg, a, 8, b)
	XTianqiBase.ABS_SKILL = true
	var e8 := XTianqiBase.abs_entry("skill_fixed_heal", 8)
	var nb := floorf(float(b.mhp) * float(e8.new.pct) / 100.0)
	_check("on.8_only_base", on8 < 0.0 and off8 < 0.0 and on8 - off8 == -(nb - 200.0), [on8, off8, nb, b.mhp])
	# 吸取：897 吸生命 5000 → 被吸的人生命上限 × pct；500 吸魔法 10000 → 魔法上限 × pct
	var e897 := XTianqiBase.abs_entry("skill_fixed_drain", 897)
	var v897 := _raw(lg, e, 897, b)
	_check("on.drain_hp_897", str(e897.new.pct_of) == "mhp" and v897 == floorf(float(b.mhp) * float(e897.new.pct) / 100.0), [v897, b.mhp, e897.new])
	var e500 := XTianqiBase.abs_entry("skill_fixed_drain", 500)
	var v500 := _raw(lg, e, 500, b)
	_check("on.drain_mp_500", str(e500.new.pct_of) == "mmp" and v500 == floorf(float(b.mmp) * float(e500.new.pct) / 100.0), [v500, b.mmp, e500.new])
	# raw 行（外壳静血装 10524：a.hp×0.2）照原值。原来拿普度众生 8021 当例子，T848 已把它改成走效果复活
	var on10524 := _raw(lg, a, 10524, b)
	XTianqiBase.ABS_SKILL = false
	var off10524 := _raw(lg, a, 10524, b)
	XTianqiBase.ABS_SKILL = true
	_check("on.raw_10524", on10524 == off10524 and on10524 < 0.0 and is_equal_approx(on10524, -float(a.hp) * 0.2), [on10524, off10524, a.hp])
	# 公式被改写、对不上 orig：照原值（警告一次）
	var sk: Dictionary = XDB.rec("Skills", 8).duplicate(true)
	sk.damage.formulaGd = "201 + a.mat"
	_check("on.mismatch", lg._formula_raw(a, sk, b) == off8 and XTianqiBase._warned.has("skill:8"), lg._formula_raw(a, sk, b))
	# 物品同号（没有 stypeId）不算
	var it := {"id": 8, "damage": {"type": 3, "formula": "200 + a.mat"}}
	_check("on.item_same_id", XTianqiBase.skill_formula(it, a, b, -1234.0) == -1234.0 and XTianqiBase.skill_abs_part(it, a, b) == -1.0)
	lg.end_battle(0)


func _off_paths() -> void:
	# 总开关关
	XTianqiBase.PHASE4 = false
	XTianqiBase.clear_cache()
	var lg := _logic(true)
	var e: XEnemy = lg.enemies[0]
	_check("off.phase4", _raw(lg, e, 1301, e) == -3000000.0, _raw(lg, e, 1301, e))
	lg.end_battle(0)
	# ABS_SKILL 关
	XTianqiBase.PHASE4 = true
	XTianqiBase.ABS_SKILL = false
	lg = _logic(true)
	e = lg.enemies[0]
	_check("off.switch", _raw(lg, e, 1301, e) == -3000000.0, _raw(lg, e, 1301, e))
	lg.end_battle(0)
	XTianqiBase.ABS_SKILL = true
	# 西游档
	lg = _logic(false)
	e = lg.enemies[0]
	var b: XActor = lg.actors[1]
	_check("off.xiyou", not XTianqiBase.on() and _raw(lg, e, 1301, e) == -3000000.0 and _raw(lg, e, 897, b) == 5000.0, [_raw(lg, e, 1301, e), _raw(lg, e, 897, b)])
	lg.end_battle(0)


## T240 复核 P3-2：after_apply 里判决、灰镰的 _lose_hp 打倒的敌人要进 fu.lethal（开头的 fu_mark 在扣血之前，原来漏记）
func _p3_2() -> void:
	XTianqiBase.PHASE4 = true
	XTianqiQiyinEffects.ENABLED = true
	for code in ["execute_normal", "judgment:on_attack"]:
		var lg := _logic(true)
		XTianqiQiyinEffects.start(lg)
		var u: XActor = lg.actors[0]
		var sk := u.attack_skill()
		var e: XEnemy = null
		for x in lg.enemies:
			if not XBossStatus.is_boss(x):
				e = x
				break
		var st: Dictionary = XTianqiQiyinEffects._store(lg)
		if st.is_empty() or e == null:
			_check("p3_2.fixture_" + code, false, [st.is_empty(), e])
			continue
		st.fx[u] = {"execute_normal": {"below_pct": 15}} if code == "execute_normal" else {"judgment:on_attack": {"max_hp_pct": 5}}
		XTianqiQiyinEffects.begin_action(lg, u, sk)
		XTianqiQiyinEffects.fu_open(lg, u)
		var before := XTianqiQiyinEffects.fu_snap(lg, u)
		e.immortal = false
		e.shield = 0.0
		e.hp = 1.0
		XTianqiQiyinEffects.after_apply(lg, u, sk, e, {"hp": 1.0})
		var lethal: bool = XTianqiQiyinEffects._fu(lg).get("lethal", []).has(e)
		XTianqiQiyinEffects.fu_note(lg, u, before)
		var kills: Array = XTianqiQiyinEffects._fu(lg).get("kills", [])
		_check("p3_2." + code, e.is_dead() and before.has(e) and lethal and kills.has(e), [e.is_dead(), before.has(e), lethal, kills.size()])
		XTianqiQiyinEffects.fu_clear(lg)
		lg.end_battle(0)


## R1 P1-1：实战（lg.apply → XDamage）屏障术 1301 敌人自疗：回量＝生命上限 × 表值（T247：1301 取 1%），普通敌、带守层者 k 的都按表回，不再被 enemy_heal 二次缩小
func _real_heal() -> void:
	XTianqiBase.PHASE4 = true
	XTianqiBase.ABS_SKILL = true
	for k in [1.0, 0.001]:
		var lg := _logic(true)
		var e: XEnemy = lg.enemies[0]
		if k != 1.0:
			e.set_meta(XTianqiNoX6.META_HP_K, k)
		var eh := XTianqiNoX6.enemy_heal(XDB.rec("Skills", 1301), e, e)
		e.hp = 1.0
		var r: Dictionary = lg.apply(e, XDB.rec("Skills", 1301), e)
		_check("real.1301_k%s" % str(k), eh < 1.0 and e.hp == minf(e.mhp, 1.0 + floorf(e.mhp * 0.01)) and e.mhp > 1.0, [eh, e.hp, e.mhp, r.get("hp")])
		# 回退：ABS_SKILL 关时照旧 3000000 × enemy_heal（不回满或回满都照原口径），只核开关能关
		XTianqiBase.ABS_SKILL = false
		e.hp = 1.0
		lg.apply(e, XDB.rec("Skills", 1301), e)
		var off_hp := e.hp
		XTianqiBase.ABS_SKILL = true
		var want_off := minf(e.mhp, 1.0 + floorf(3000000.0 * eh))
		_check("real.1301_off_k%s" % str(k), absf(off_hp - want_off) <= 1.0, [off_hp, want_off, eh])
		lg.end_battle(0)


## R1 P1-1：混合公式 3570（450＋魔攻×1000），敌人给敌人：结果＝（原式−新底数）× 缩放 ＋ 新底数（底数那截不再乘 enemy_heal）
func _split() -> void:
	XTianqiBase.PHASE4 = true
	XTianqiBase.ABS_SKILL = true
	var lg := _logic(true)
	var e: XEnemy = lg.enemies[0]
	var e2: XEnemy = lg.enemies[1] if lg.enemies.size() > 1 else e
	e2.set_meta(XTianqiNoX6.META_HP_K, 0.01)
	var sk: Dictionary = XDB.rec("Skills", 3570).duplicate(true)
	sk.damage.elementId = 0  # 不取元素加成（frame 只给 healingMultiplier），倍率只剩 rec
	var raw := lg._formula_raw(e, sk, e2)
	var part := XTianqiBase.skill_abs_part(sk, e, e2)
	var eh := XTianqiNoX6.enemy_heal(sk, e, e2)
	var opt := {"rawValue": raw, "variance": false}
	var frame := {"healingMultiplier": 1.0, "healingTaken": 1.0}
	var full: float = XDamage._healing(sk, e, e2, opt, lg.vars(), frame).settled
	var probe: Dictionary = sk.duplicate(true)
	probe.damage.formula = "b.mhp"  # enemy_heal 见 mhp 不缩：量出 1 点回复的倍率（元素、rec）
	var unit: float = XDamage._healing(probe, e, e2, {"rawValue": -1.0, "variance": false}, lg.vars(), frame).settled
	var want := ((raw + part) * eh - part) * absf(unit)
	_check("split.3570", part > 0.0 and eh < 1.0 and raw < -part and absf(full - want) <= 1e-6 * maxf(1.0, absf(want)), [full, want, raw, part, eh, unit])
	XTianqiBase.ABS_SKILL = false
	var old: float = XDamage._healing(sk, e, e2, {"rawValue": lg._formula_raw(e, sk, e2), "variance": false}, lg.vars(), frame).settled
	XTianqiBase.ABS_SKILL = true
	_check("split.3570_off_all_scaled", absf(old - (-(450.0 + float(e.mat) * 1000.0)) * eh * absf(unit)) <= 1e-6 * maxf(1.0, absf(old)), [old, e.mat, eh])
	lg.end_battle(0)


## ENEMY_HEAL_CAP：敌人给敌人的固定回复百分比封顶（100＝不封顶，T247 起默认 100；0 见 _cap0）；我方回复不受影响
func _cap() -> void:
	XTianqiBase.PHASE4 = true
	XTianqiBase.ABS_SKILL = true
	var lg := _logic(true)
	var e: XEnemy = lg.enemies[0]
	var a: XActor = lg.actors[0]
	var b: XActor = lg.actors[1]
	XTianqiBase.ENEMY_HEAL_CAP = 30
	var v := _raw(lg, e, 1301, e)
	_check("cap.enemy", v == -floorf(float(e.mhp) * 1.0 / 100.0), [v, e.mhp])  # 表值 1% 低于封顶，照表
	XTianqiBase.ENEMY_HEAL_CAP = 10
	var p3968 := XTianqiBase.skill_abs_part(XDB.rec("Skills", 3968), e, e)
	_check("cap.enemy_clamped", p3968 == floorf(float(e.mhp) * 10.0 / 100.0), [p3968, e.mhp])  # 3968 表值 22% 被封到 10%
	_check("cap.actor_free", XTianqiBase.skill_abs_part(XDB.rec("Skills", 1218), a, b) == floorf(float(b.mhp)), XTianqiBase.skill_abs_part(XDB.rec("Skills", 1218), a, b))
	XTianqiBase.ENEMY_HEAL_CAP = 100
	lg.end_battle(0)


## ENEMY_HEAL_CAP＝0（回退用）：敌人自疗的底数这部分回 0；1301 实战不回；3570 只剩魔攻项；我方回复照表
func _cap0() -> void:
	XTianqiBase.PHASE4 = true
	XTianqiBase.ABS_SKILL = true
	XTianqiBase.ENEMY_HEAL_CAP = 0
	var lg := _logic(true)
	var e: XEnemy = lg.enemies[0]
	var a: XActor = lg.actors[0]
	var b: XActor = lg.actors[1]
	_check("cap0.part", XTianqiBase.skill_abs_part(XDB.rec("Skills", 1301), e, e) == 0.0)
	_check("cap0.1301_formula", _raw(lg, e, 1301, e) == 0.0, _raw(lg, e, 1301, e))
	_check("cap0.3570_attr_only", _raw(lg, e, 3570, e) == -float(e.mat) * 1000.0, [_raw(lg, e, 3570, e), e.mat])
	e.hp = 1.0
	lg.apply(e, XDB.rec("Skills", 1301), e)
	_check("cap0.1301_real", e.hp == 1.0, e.hp)
	_check("cap0.actor_free", XTianqiBase.skill_abs_part(XDB.rec("Skills", 1218), a, b) == floorf(float(b.mhp)))
	lg.end_battle(0)


## T247（D229 乙）：16 招敌人自疗按原版占比填整数 %，ENEMY_HEAL_CAP＝100：表值、实战回量＝生命上限×表值
func _t247() -> void:
	XTianqiBase.PHASE4 = true
	XTianqiBase.ABS_SKILL = true
	XTianqiBase.ENEMY_HEAL_CAP = 100
	var want := {341: 21, 482: 15, 631: 14, 680: 30, 906: 1, 921: 1, 1040: 1, 1130: 1, 1301: 1, 1715: 1, 1738: 1, 1988: 1, 2433: 1, 2565: 1, 2663: 1, 3968: 22}
	var bad := []
	for id in want:
		var e := XTianqiBase.abs_entry("skill_fixed_heal", int(id))
		if e.is_empty() or int(e.new.pct) != int(want[id]) or str(e.new.pct_of) != "mhp" or e.new.has("over100"):
			bad.append(id)
	_check("t247.table16", bad.is_empty(), bad)
	_t248_cd()
	var lg := _logic(true)
	var e: XEnemy = lg.enemies[0]
	for id in [1301, 680, 341]:
		var pct := float(want[id])
		var v := _raw(lg, e, id, e)
		var sk: Dictionary = XDB.rec("Skills", id)
		var base := float(XTianqiBase.abs_entry("skill_fixed_heal", id).new.base)
		var tail: float = 0.0  # 三招公式都是纯常数，没有属性项
		_check("t247.real_%d" % id, v == -floorf(float(e.mhp) * pct / 100.0) + tail and e.mhp > 0.0 and base > 0.0 and not sk.is_empty(), [v, e.mhp, pct])
	e.hp = 1.0
	lg.apply(e, XDB.rec("Skills", 1301), e)
	_check("t247.1301_apply", e.hp == minf(float(e.mhp), 1.0 + floorf(float(e.mhp) * 0.01)), [e.hp, e.mhp])
	lg.end_battle(0)


## T248（Kyo 11-19）：680 圣光术回生命上限 30%＋3 回合冷却（只天启篇）：放完冷却 3，每回合开始 −1，第 3 个回合开始时清零可再放
func _t248_cd() -> void:
	var lg := _logic(true)
	var e: XEnemy = lg.enemies[0]
	var sk: Dictionary = XDB.rec("Skills", 680)
	_check("t248.meta_cd3", str(sk.get("meta", {}).get("Cooldown", "")).strip_edges() == "3", sk.get("meta", {}).get("Cooldown"))
	e.hp = 1.0
	_check("t248.heal30", _raw(lg, e, 680, e) == -floorf(float(e.mhp) * 0.30), _raw(lg, e, 680, e))
	_check("t248.usable_before", e.cooldown_left(680) == 0)
	e.pay_cooldown(sk)
	var seq := [e.cooldown_left(680)]
	for i in 3:
		e.update_cooldowns()
		seq.append(e.cooldown_left(680))
	_check("t248.cd_seq", seq == [3, 2, 1, 0], seq)
	lg.end_battle(0)
	var lg2 := _logic(false)
	var sk2: Dictionary = XDB.rec("Skills", 680)
	_check("t248.xiyou_no_cd", not sk2.get("meta", {}).has("Cooldown"), sk2.get("meta", {}).get("Cooldown"))
	lg2.end_battle(0)
