extends Node
## 天启篇七印装备战斗效果（XTianqiQiyinEffects）专项：
## 一、认装备：mark 打标记、套装件数、2／3／5 档按件数生效、武器印记／真印追加／独有、不立文字刻一条、同码只取一条。
## 二、伤害乘区：白印 3 件看减益、灰印 2 件斩杀线、黑真印无视防御、天平技能 +33% 与消耗 ×2、夺和大刀承伤 +15%、神器全队只生效一件。
## 三、消耗、最大生命：黑印 2 件 −15%、殉印 2 件生命 +15%。
## 四、行动与回合：疫叠层与回合末结算、判决、免死、替挡、击倒再动、砝码与必暴、默印 5 件沉默、灰镰处决与不能复活。
## 五、开关关掉、原版档：一条都不生效；整回合实跑不报错。
## 用天启篇开局建的存档（艰险）打敌群 2；装备直接造实例、打标记。

const ARMOR_ID := 1
const WEAPON_ID := 1

var results: Array = []


func _ready() -> void:
	XTianqiBalance.data()["combat_rules"]["base_damage"] = 0.13  # T501：本测试测机制不测 K，木桩血量按 K=0.13、敌人生命不折算写的；
	XTianqiBalance.data()["combat_rules"]["enemy_hp_pct"] = 100  # K 0.5＋敌人生命 ×40% 等于有效伤害 ×9.6，木桩会被一击打死，这里两项一起钉回旧口径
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
		s.actor(id).recover_all()
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	return lg


## 给角色穿上七印装备：marks 是 mark() 的描述列表；套装件放防具格，武器放武器格
func _wear(a: XActor, marks: Array) -> void:
	a.keep_unequippable = true  # 夹具直接塞实例（部位、甲种不一定对得上），不让 refresh 卸掉
	var slot := 1
	for m in marks:
		var kind := "weapon" if str(m.kind) == "weapon" else "armor"
		var inst := XGear.create(kind, WEAPON_ID if kind == "weapon" else ARMOR_ID, a.state if "state" in a else XState.current)
		if inst.is_empty():
			inst = {"kind": kind, "name": "测试", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 1 if kind == "weapon" else 3}
		XTianqiQiyinEffects.mark(inst, m)
		if kind == "weapon":
			a.equips[0] = inst
		else:
			while slot < a.equips.size() - 1 and a.equips[slot] != null and not a.equips[slot].is_empty() and not XTianqiQiyinEffects.mark_of(a.equips[slot]).is_empty():
				slot += 1
			if slot >= a.equips.size():
				a.equips.append(inst)
			else:
				a.equips[slot] = inst
			slot += 1
	a.param_mark_dirty()
	a.param_refresh()


func _gear_set(seal: String, n: int, true_seal := false) -> Array:
	var parts := ["head", "body", "hands", "waist", "legs", "feet"]
	var out := []
	for i in n:
		out.append({"kind": "set", "seal": seal, "part": parts[i], "true_seal": true_seal})
	return out


func _hit(scope := 1, id := 99999, element := 0) -> Dictionary:
	return {"id": id, "scope": scope, "damage": {"type": 1, "elementId": element, "critical": true, "variance": 0, "formula": "1"}, "effects": [], "stypeId": 1, "mpCost": 100, "tpCost": 20}


func _final(ops: Array) -> float:
	var m := 1.0
	for o in ops:
		if str(o.field) == "finalMultiplier":
			m *= float(o.value)
	return m


## 伤害加成总账期二（POOL_QIYIN）：条件增伤 ＋x 进池；这里按「1＋该字段的 add 合计」比，和旧的 finalMultiplier 写法同一个数
func _pool(ops: Array, field := "finalAdd") -> float:
	var m := 1.0
	for o in ops:
		if str(o.field) == field and str(o.op) == "add":
			m += float(o.value)
	return m


func _field(ops: Array, field: String) -> float:
	var m := 1.0
	for o in ops:
		if str(o.field) == field and str(o.op) == "mul":
			m *= float(o.value)
	return m


func _fresh(lg: XBattleLogic) -> void:
	XTianqiQiyinEffects.start(lg)


## 按绝对值直接扣敌人血的我方效果，期望值照 XTianqiNoX6.scale_direct 的次序算：去全队 ×6（O-470）开着先缩 hp_unit，
## 再乘出手人的 K（期四「天启注视」×烙印，T220 R1 小A P2-1：原来漏乘 K，只能在期四关着时过）；各步向下取整、至少 1
static func _sd(v: float, who = null) -> float:
	var r := v
	var u := XTianqiNoX6.hp_unit()
	if XTianqiNoX6.on() and u != 1.0:
		r = maxf(1.0, floorf(r * u))
	var k := XTianqiBase.k_for(who) if who != null else 1.0
	if k != 1.0:
		r = maxf(1.0, floorf(r * k))
	return r


func _run() -> void:
	# T220 R1（小A P2-1）：照默认（期四开）跑；直接扣血的期望值按 scale_direct 乘 K。期四关着那一支由 _phase4_off 补跑一遍
	_check("phase4_default_on", XTianqiBase.PHASE4)
	XMessageBox.auto = true
	seed(20261112)
	XTianqiQiyinGear.reload_table()
	_marks()
	_damage()
	_cost_hp()
	_actions()
	_burst_views()
	_switches()
	# 期四关着（回退）那一支：伤害类照原来的量级再跑一遍（K 按 1、只缩 hp_unit）
	XTianqiBase.PHASE4 = false
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()
	_damage()
	XTianqiBase.PHASE4 = true
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _marks() -> void:
	var lg := _logic()
	var a: XActor = lg.actors[0]
	_wear(a, _gear_set("bai", 3) + _gear_set("hong", 2) + [{"kind": "weapon", "seal": "hei", "wtype": "gun", "true_seal": true}])
	var c := XTianqiQiyinEffects.set_counts(a)
	_check("count_bai3_hong2", int(c.get("bai", 0)) == 3 and int(c.get("hong", 0)) == 2, c)
	var fx := XTianqiQiyinEffects.fold(XTianqiQiyinEffects.gear_effects(a))
	_check("bai_2_3_on", fx.has("dot_dealt_pct") and fx.has("dmg_per_target_debuff_pct"), fx.keys())
	_check("bai_5_off", not fx.has("dot_extra_tick"))
	_check("hong_2_on_3_off", fx.has("aoe_skill_dmg_pct") and not fx.has("kill_stack_dmg_pct"))
	_check("gun_mark_true_unique", fx.has("single_action_dmg_pct") and fx.has("ignore_def_pct") and fx.has("mp_dump"), fx.keys())
	var m := {}
	XTianqiQiyinEffects.mark(m, {"kind": "weapon", "seal": "hei", "wtype": "拳套"})
	_check("weapon_key_by_cn_name", str(m.qiyin.key) == "yilijiangshihui", m)
	var rng := XRandomStream.create("0000000000000007", "qiyin_test")
	var mo := {}
	XTianqiQiyinEffects.mark(mo, {"kind": "weapon", "seal": "mo", "wtype": "sword"}, rng)
	_check("buliwenzi_engraves_other", str(mo.qiyin.key) == "buliwenzi" and XTianqiQiyinEffects.unique_pool().has(str(mo.qiyin.unique)) and XTianqiQiyinEffects.unique_pool().size() == 12, mo)
	var b: XActor = lg.actors[1]
	_wear(b, [{"kind": "weapon", "seal": "mo", "key": "buliwenzi", "unique": "zhige"}])
	var bfx := XTianqiQiyinEffects.fold(XTianqiQiyinEffects.gear_effects(b))
	_check("buliwenzi_mark_plus_borrowed", bfx.has("normal_attack_as_skill") and bfx.has("hit_count_burst") and not bfx.has("random_unique"), bfx.keys())
	var j := XTianqiQiyinEffects.fold([{"code": "judgment", "trigger": "on_hit", "max_hp_pct": 5}, {"code": "judgment", "trigger": "on_attack", "max_hp_pct": 5}, {"code": "max_hp_pct", "value": 15}, {"code": "max_hp_pct", "value": 99}])
	_check("fold_judgment_split_same_code_first", j.has("judgment:on_hit") and j.has("judgment:on_attack") and int(j.max_hp_pct.value) == 15, j.keys())


func _damage() -> void:
	var lg := _logic()
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	_fresh(lg)
	_check("no_gear_no_ops", XTianqiQiyinEffects.damage_ops(_hit(), a, e).is_empty())
	_wear(a, _gear_set("hui", 2))
	_fresh(lg)
	e.hp = e.mhp * 0.4
	_check("hui2_low_target", is_equal_approx(_pool(XTianqiQiyinEffects.damage_ops(_hit(), a, e)), 1.15) and _final(XTianqiQiyinEffects.damage_ops(_hit(), a, e)) == 1.0, XTianqiQiyinEffects.damage_ops(_hit(), a, e))
	XTianqiLedger.POOL_QIYIN = false
	_check("hui2_switch_off_old_mult", is_equal_approx(_final(XTianqiQiyinEffects.damage_ops(_hit(), a, e)), 1.15), XTianqiQiyinEffects.damage_ops(_hit(), a, e))
	XTianqiLedger.POOL_QIYIN = true
	e.hp = e.mhp
	_check("hui2_full_target", XTianqiQiyinEffects.damage_ops(_hit(), a, e).is_empty())
	var b: XActor = lg.actors[1]
	_wear(b, _gear_set("bai", 3))
	_fresh(lg)
	_check("bai3_no_debuff", XTianqiQiyinEffects.damage_ops(_hit(), b, e).is_empty())
	e.buffs[2] = -1
	e.buffs[3] = -1
	_check("bai3_two_debuffs", is_equal_approx(_pool(XTianqiQiyinEffects.damage_ops(_hit(), b, e)), 1.1))
	e.buffs[2] = 0
	e.buffs[3] = 0
	var c: XActor = lg.actors[2]
	_wear(c, [{"kind": "weapon", "seal": "hei", "wtype": "fist", "true_seal": true}])
	_fresh(lg)
	var ops := XTianqiQiyinEffects.damage_ops(_hit(), c, e)
	_check("hei_true_ignore_def", ops.any(func(o): return str(o.field) == "physicalDefenseRate" and is_equal_approx(float(o.value), 0.67)), ops)
	# 神器：全队只生效出战顺序里第一个
	var d: XActor = lg.actors[3]
	_wear(d, [{"kind": "artifact", "key": "scales"}])
	_wear(c, [{"kind": "artifact", "key": "great_sword"}])
	_fresh(lg)
	var owner = lg.get_meta("xqiyin").artifact_owner
	_check("artifact_first_in_order", is_same(owner, c), owner)
	_check("great_sword_taken_up", is_equal_approx(_field(XTianqiQiyinEffects.damage_ops(_hit(), e, c), "incomingMultiplier"), 1.15) and _final(XTianqiQiyinEffects.damage_ops(_hit(), e, c)) == 1.0)  # 打到我方：期二起记在承伤（靶）上
	_check("scales_inactive_second", XTianqiQiyinEffects.damage_ops(_hit(), d, e).is_empty())
	_check("great_sword_kill_extra", XTianqiQiyinEffects.effects(lg, c).has("kill_extra_action"))


func _cost_hp() -> void:
	var lg := _logic()
	var a: XActor = lg.actors[0]
	var mhp0 := a.mhp
	_wear(a, _gear_set("hei", 2) + _gear_set("xun", 2))
	_fresh(lg)
	var cost := XTianqiQiyinEffects.cost(a, _hit(), {"mp": 100, "tp": 20})
	_check("hei2_cost", int(cost.mp) == 85 and int(cost.tp) == 17, cost)
	_check("xun2_mhp_rate", is_equal_approx(XTianqiQiyinEffects.param_rate(a, 0), 1.15) and is_equal_approx(XTianqiQiyinEffects.param_rate(a, 2), 1.0))
	_check("xun2_mhp_applied", a.mhp > mhp0, [mhp0, a.mhp])
	var b: XActor = lg.actors[1]
	_wear(b, [{"kind": "artifact", "key": "scales"}])
	_fresh(lg)
	_check("scales_cost_double", int(XTianqiQiyinEffects.cost(b, _hit(), {"mp": 100, "tp": 20}).mp) == 200)
	_check("scales_skill_dmg", is_equal_approx(_pool(XTianqiQiyinEffects.damage_ops(_hit(), b, lg.enemies[0]), "normalAdd"), 1.33))  # 天平进①


func _actions() -> void:
	var lg := _logic()
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	# 疫：命中叠层，回合末按物攻 10% × 层数
	_wear(a, [{"kind": "weapon", "seal": "bai", "wtype": "hidden"}])
	_fresh(lg)
	var sk := _hit()
	XTianqiQiyinEffects.begin_action(lg, a, sk)
	XTianqiQiyinEffects.after_apply(lg, a, sk, e, {"hp": 100.0})
	XTianqiQiyinEffects.after_apply(lg, a, sk, e, {"hp": 100.0})
	_check("plague_two_stacks", XTianqiQiyinEffects.plague_of(lg, e) == 2)
	XTianqiQiyinEffects.end_action(lg, a, sk)
	var hp0 := e.hp
	XTianqiQiyinEffects.end_turn(lg)
	var expect := _sd(floorf(a.atk * 0.1 * 2), a)
	_check("plague_tick", is_equal_approx(hp0 - e.hp, expect) or (e.shield > 0.0), [hp0 - e.hp, expect])
	# 判决：攻击时追加最大生命 5%
	var b: XActor = lg.actors[1]
	_wear(b, [{"kind": "weapon", "seal": "xun", "wtype": "blunt"}])
	_fresh(lg)
	e.recover_all()
	e.shield = 0.0
	b.hp = b.mhp
	hp0 = e.hp
	XTianqiQiyinEffects.begin_action(lg, b, sk)
	XTianqiQiyinEffects.after_apply(lg, b, sk, e, {"hp": 1.0})
	XTianqiQiyinEffects.after_apply(lg, b, sk, e, {"hp": 1.0})
	_check("judgment_once_per_target", is_equal_approx(hp0 - e.hp, _sd(floorf(b.mhp * 0.05), b)), [hp0 - e.hp, b.mhp, XTianqiBase.k_for(b)])
	XTianqiQiyinEffects.end_action(lg, b, sk)
	# 免死（灰印 5 件）一场一次
	var c: XActor = lg.actors[2]
	_wear(c, _gear_set("hui", 5))
	_fresh(lg)
	c.recover_all()
	c.shield = 0.0
	var v := XTianqiQiyinEffects.hp_damage(lg, e, c, c.hp + 999.0)
	_check("cheat_death_leaves_1", is_equal_approx(v, c.hp - 1.0), [v, c.hp])
	_check("cheat_death_once", is_equal_approx(XTianqiQiyinEffects.hp_damage(lg, e, c, c.hp + 999.0), c.hp + 999.0))
	XTianqiQiyinEffects.doom_kill = true
	_fresh(lg)
	_check("cheat_death_not_vs_doom", is_equal_approx(XTianqiQiyinEffects.hp_damage(lg, e, c, c.hp + 999.0), c.hp + 999.0))
	XTianqiQiyinEffects.doom_kill = false
	# 替挡（殉印 3 件）：生命最低的队友挨打，持有者挡一半
	var g: XActor = lg.actors[3]
	_wear(g, _gear_set("xun", 3))
	_fresh(lg)
	for x in lg.actors:
		x.param_mark_dirty()
		x.param_refresh()
		x.refresh_resources()
		x.recover_all()
		x.shield = 0.0
	var low: XActor = lg.actors[0]
	low.hp = low.mhp * 0.2
	var g0 := g.hp
	var got := XTianqiQiyinEffects.hp_damage(lg, e, low, 100.0)
	_check("guard_half", is_equal_approx(got, 50.0) and is_equal_approx(g0 - g.hp, 50.0), [got, g0 - g.hp])
	_guard_seq(lg, e, g)
	# 击倒后再行动（红印 5 件）每回合一次
	var h: XActor = lg.actors[1]
	_wear(h, _gear_set("hong", 5))
	_fresh(lg)
	var e2: XEnemy = lg.enemies[0]
	e2.recover_all()
	XTianqiQiyinEffects.begin_action(lg, h, sk)
	e2.hp = 0.0
	lg._die(e2)
	XTianqiQiyinEffects.after_apply(lg, h, sk, e2, {"hp": 10.0, "state_value": 10.0})
	lg.current_order.clear()
	XTianqiQiyinEffects.end_action(lg, h, sk)
	_check("kill_extra_action", lg.current_order.size() == 1 and is_same(lg.current_order[0], h), lg.current_order.size())
	_check("kill_stack_counted", int(lg.get_meta("xqiyin").units[h].kills) == 1)
	# 砝码（黑印 3、5 件）：回合开始得层，满 5 层必暴、暴伤 +50%
	var w: XActor = lg.actors[2]
	_wear(w, _gear_set("hei", 5))
	_fresh(lg)
	for i in 5:
		XTianqiQiyinEffects.start_turn(lg)
	_check("weights_capped_5", int(lg.get_meta("xqiyin").units[w].weights) == 5)
	var en: XEnemy = lg.enemies[-1]
	en.recover_all()
	XTianqiQiyinEffects.begin_action(lg, w, sk)
	var wops := XTianqiQiyinEffects.damage_ops(sk, w, en)
	_check("weights_dmg_crit", is_equal_approx(_pool(wops), 1.75) and wops.any(func(o): return str(o.field) == "criticalAdd") and XTianqiQiyinEffects.cri(lg, w, 0.1) == 1.0, wops)
	XTianqiQiyinEffects.end_action(lg, w, sk)
	_check("weights_spent", int(lg.get_meta("xqiyin").units[w].weights) == 0)
	# 默印 5 件：敌方沉默
	var m: XActor = lg.actors[4] if lg.actors.size() > 4 else lg.actors[3]
	_wear(m, _gear_set("mo", 5))
	_fresh(lg)
	_check("silence_all", XTianqiQiyinEffects.use_silence_all(lg, m) and XTianqiQiyinEffects.silenced(lg, en))
	_check("silence_once", not XTianqiQiyinEffects.use_silence_all(lg, m))
	_check("silence_blocks_skill", not lg.can_use(en, {"id": 99999, "occasion": 0, "stypeId": 1, "damage": {"type": 1}}))
	# 灰镰：处决普通敌人；不能复活
	var s2: XActor = lg.actors[0]
	_wear(s2, [{"kind": "artifact", "key": "grey_scythe"}])
	lg.remove_meta("xqiyin")
	for x in lg.actors:
		if x != s2:
			for i in x.equips.size():
				if x.equips[i] != null and XTianqiQiyinEffects.mark_of(x.equips[i]).get("kind", "") == "artifact":
					x.equips[i] = {}
	_fresh(lg)
	var mob: XEnemy = null
	for x in lg.enemies:
		x.recover_all()
		if not XBossStatus.is_boss(x):
			mob = x
	if mob != null:
		mob.hp = mob.mhp * 0.1
		XTianqiQiyinEffects.begin_action(lg, s2, sk)
		XTianqiQiyinEffects.after_apply(lg, s2, sk, mob, {"hp": 1.0})
		XTianqiQiyinEffects.end_action(lg, s2, sk)
		_check("scythe_execute", mob.is_dead())
	_check("scythe_no_revive", XTianqiQiyinEffects.blocks_revive(s2))


## 替挡在敌方群体多段序列招里（T234 P2-1）：序列期间我方全挂 IMMORTAL，第一段把一名队友打到 0 血（不倒、等收尾），
## 后续段：0 血的不再被当成「生命最低」锁定（不然真正残血的队友没人挡），0 血的替挡者也不白挡。DOWN_RULE 关回到旧口径。
## 按段直接调 hp_damage 重放（同序列路：每段每个目标走一次 execute_hp_damage），不取随机数
func _guard_seq(lg: XBattleLogic, e: XEnemy, g: XActor) -> void:
	var low: XActor = lg.actors[0]
	var down: XActor = lg.actors[1]
	for on in [true, false]:
		XTianqiQiyinEffects.DOWN_RULE = on
		var tag := "on" if on else "off"
		_fresh(lg)
		for x in lg.actors:
			x.recover_all()
			x.shield = 0.0
			x.immortal = true  # 序列开始挂 IMMORTAL
		low.hp = low.mhp * 0.5
		down.hp = 1.0
		# 第一段：群体打到每个人；down 吃满致命一段、0 血挂着
		for x in lg.actors:
			var v := XTianqiQiyinEffects.hp_damage(lg, e, x, 2.0 if is_same(x, down) else 1.0)  # down 1 血：吃 2（替挡分走 1）正好 0 血
			x.hp = maxf(0.0, x.hp - v)
		_check("guard_seq_down_zero_%s" % tag, down.hp <= 0.0 and down.is_alive(), [down.hp, down.is_alive()])
		# 第二段：残血的 low 挨打
		var g0 := g.hp
		var got := XTianqiQiyinEffects.hp_damage(lg, e, low, 100.0)
		if on:
			_check("guard_seq_low_guarded", is_equal_approx(got, 50.0) and is_equal_approx(g0 - g.hp, 50.0), [got, g0 - g.hp])
		else:
			_check("guard_seq_off_old", is_equal_approx(got, 100.0) and is_equal_approx(g0, g.hp), [got, g0 - g.hp])
		# 第二段：0 血的 down 挨打
		g0 = g.hp
		got = XTianqiQiyinEffects.hp_damage(lg, e, down, 100.0)
		if on:
			_check("guard_seq_down_not_locked", is_equal_approx(got, 100.0) and is_equal_approx(g0, g.hp), [got, g0 - g.hp])
		else:
			_check("guard_seq_off_locks_down", is_equal_approx(got, 50.0) and is_equal_approx(g0 - g.hp, 50.0), [got, g0 - g.hp])
	# 替挡者自己 0 血挂 IMMORTAL：开＝不替挡（扣不动血；low 是站着的里生命最低，只有 g 那一关拦得住）；
	# 关＝旧口径：0 血的 g 自己成了「生命最低」，low 没人挡
	for on in [true, false]:
		XTianqiQiyinEffects.DOWN_RULE = on
		_fresh(lg)
		for x in lg.actors:
			x.recover_all()
			x.shield = 0.0
			x.immortal = true
		low.hp = low.mhp * 0.2
		g.hp = 0.0
		var got := XTianqiQiyinEffects.hp_damage(lg, e, low, 100.0)
		if on:
			_check("guard_seq_guard_down_skips", is_equal_approx(got, 100.0), got)
		else:
			_check("guard_seq_guard_down_off_old", is_equal_approx(got, 100.0), got)
	XTianqiQiyinEffects.DOWN_RULE = true
	for x in lg.actors:
		x.immortal = false
		x.recover_all()
		x.shield = 0.0


func _switches() -> void:
	# 整回合实跑：全队穿满不报错
	var lg := _logic()
	var sets := ["bai", "hong", "hei", "hui", "xun"]
	var types := ["bow", "sword", "gun", "katana", "spear"]
	for i in mini(5, lg.actors.size()):
		_wear(lg.actors[i], _gear_set(sets[i], 5) + [{"kind": "weapon", "seal": sets[i], "wtype": types[i], "true_seal": true}])
	_fresh(lg)
	var t0 := lg.turn
	for k in 3:
		if lg.is_over():
			break
		lg.run_turn({})
	_check("run_turns_ok", lg.turn > t0, lg.turn)
	lg.end_battle(0)
	_check("finish_clears", not lg.has_meta("xqiyin"))
	# 开关关掉
	XTianqiQiyinEffects.ENABLED = false
	var lg2 := _logic()
	var a: XActor = lg2.actors[0]
	_wear(a, _gear_set("hui", 2) + _gear_set("xun", 2))
	_fresh(lg2)
	lg2.enemies[0].hp = lg2.enemies[0].mhp * 0.2
	_check("off_no_store", not lg2.has_meta("xqiyin"))
	_check("off_no_ops", XTianqiQiyinEffects.damage_ops(_hit(), a, lg2.enemies[0]).is_empty())
	_check("off_param_rate", XTianqiQiyinEffects.param_rate(a, 0) == 1.0)
	XTianqiQiyinEffects.ENABLED = true
	# 原版档
	var lg3 := _logic(false)
	var b: XActor = lg3.actors[0]
	_wear(b, _gear_set("hui", 2))
	_fresh(lg3)
	_check("legacy_no_store", not lg3.has_meta("xqiyin"))
	_check("legacy_cost_unchanged", XTianqiQiyinEffects.cost_mult(b, _hit()) == 1.0)


## 评审 v0.1 第 8 条（gpt 核查返修）：攒段横扫多段打同一目标，走整次行动时每段命中的画面快照是那一段打完的血量
func _burst_views() -> void:
	XTianqiQiyinEffects.ZHIGE_T838 = false  # D481 后一次只补 1 段；这里验连着几段各自取快照，用回退的 5 段
	var lg := _logic()
	var u: XActor = lg.actors[0]
	_wear(u, [{"kind": "weapon", "seal": "mo", "key": "buliwenzi", "unique": "zhige"}])
	_fresh(lg)
	var e: XEnemy = lg.enemies[0]
	for x in lg.enemies:
		x.recover_all()
		x.shield = 0.0
	XTianqiQiyinEffects._unit(lg, u).burst = 1
	lg.current_order.clear()
	var logs := lg.act(u, u.attack_skill(), e)
	var hits := logs.filter(func(l): return l is Dictionary and l.get("type") == "hit" and is_same(l.get("target"), e) and float(l.get("hp", 0.0)) > 0.0)
	var hps := hits.map(func(l): return float(l.get("views", {}).get(e, {}).get("hp", -1.0)))
	var down := hps.size() >= 3 and not hps.has(-1.0)
	for i in range(1, hps.size()):
		down = down and hps[i] < hps[i - 1]
	XTianqiQiyinEffects.ZHIGE_T838 = true
	_check("review8_burst_views_each_hit", down, hps)
	_check("review8_burst_first_not_final", hps.size() >= 2 and hps[0] > e.hp, [hps, e.hp])
	lg.end_battle(0)
