extends Node
## T1032：武器 426 碎骨巨棒在启封的「碎骨」——普通攻击后 30% 追加一击（物理攻击×25%）并附加碎甲（按地系抗性判定，首领 2 回合）。
## 查：卡面与掉落详情、触发几率与追加倍率、碎甲回合、首领减半、地系抗性、没装备和关开关时不出、西游档不认。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const LINE := "「碎骨」　普通攻击后 30% 追加一击（物攻 ×25%），命中时附加「碎甲」（物理抗性 −10%，3 回合；按目标地系抗性判定，对首领为 2 回合）"

var checks: Array = []
var passed := 0


func _check(name: String, ok: bool, got = null) -> void:
	checks.append(name)
	if ok:
		passed += 1
	else:
		print("FAIL ", name, " ", got)


func _card() -> Array:
	return XTianqiGearCard.build(XGear.template("weapon", 426)).rows.map(func(r): return str(r.text))


## 打 n 下普通攻击。boss：目标当首领；earth：给首领目标发一张地系无效的元素牌；wear：带不带 426
func _run(s: XState, n: int, boss := false, earth := false, wear := true) -> Dictionary:
	s.party.clear()
	s.battle_slots.clear()
	s.add_actor(4)
	var a: XActor = s.actor(4)
	a.change_level(18)
	var logic := XBattleLogic.new()
	logic.setup(3, s, XBattleRandom.create("0000000000001032"))
	a.equips[0] = XGear.template("weapon", 426) if wear else null
	var e: XEnemy = logic.enemies[0]
	var p: Array = []
	for i in 8:
		p.append(e.param(i))
	p[0] = 1e9
	e.zq_ref = {"p": p, "k": 1.0}
	e.boss_difficulty_boss = boss
	if earth:  # 启封敌人的抗性看元素牌：当首领，给它这只发一张地系无效的固定牌
		XTianqiElements.store(s).fixed["dungeon_boss:%d" % e.enemy_id] = {"weak": [], "resist": [], "immune": [4]}
	e.hp = e.mhp
	logic.act(a, XDB.rec("Skills", 1), e)  # 开场那一下带先手类一次性效果，不计
	var out := {"procs": 0, "states": 0, "stray": 0, "plain": [], "extra": [], "turns": {}, "n": n}
	for i in n:
		e.hp = e.mhp
		if e.is_state_affected(12):
			e.remove_state(12)
		var logs := logic.act(a, XDB.rec("Skills", 1), e)
		var rc: bool = logs.any(func(l): return str(l.get("type", "")) == "action" and bool(l.get("recast", false)))
		if rc:
			out.procs += 1
		if e.is_state_affected(12):
			out.states += 1
			out.turns[int(e.state_turns.get(12, -1))] = true
			if not rc:
				out.stray += 1
		(out.extra if rc else out.plain).append(float(e.mhp) - float(e.hp))
	return out


## 整场总伤害：n 次普攻累加。high＝目标物抗抬到与攻击相当；no_armor＝追加照出、碎甲打上立刻拿掉
func _total(s: XState, n: int, high: bool, no_armor: bool, seed_s := "0000000000001032") -> float:
	s.party.clear()
	s.battle_slots.clear()
	s.add_actor(4)
	var a: XActor = s.actor(4)
	a.change_level(18)
	var logic := XBattleLogic.new()
	logic.setup(3, s, XBattleRandom.create(seed_s))
	a.equips[0] = XGear.template("weapon", 426)
	var e: XEnemy = logic.enemies[0]
	var p: Array = []
	for i in 8:
		p.append(e.param(i))
	p[0] = 1e9
	if high:
		p[3] = float(a.atk)
	e.zq_ref = {"p": p, "k": 1.0}
	e.hp = e.mhp
	logic.act(a, XDB.rec("Skills", 1), e)
	var sum := 0.0
	var left := 0
	for i in n:
		e.hp = e.mhp
		if e.is_state_affected(12) and (no_armor or left <= 0):
			e.remove_state(12)
		var logs := logic.act(a, XDB.rec("Skills", 1), e)
		sum += float(e.mhp) - float(e.hp)
		if logs.any(func(l): return str(l.get("type", "")) == "action" and bool(l.get("recast", false))) and e.is_state_affected(12):
			left = 3
		else:
			left -= 1
	return sum


## 交单前挑错（附则 G）：夹别的动作、打倒目标、两条爆伤同时在
func _edges(s: XState) -> void:
	s.party.clear()
	s.battle_slots.clear()
	s.add_actor(4)
	var a: XActor = s.actor(4)
	a.change_level(18)
	var logic := XBattleLogic.new()
	logic.setup(3, s, XBattleRandom.create("0000000000001032"))
	a.equips[0] = XGear.template("weapon", 426)
	var recast := func(logs: Array) -> bool:
		return logs.any(func(l): return str(l.get("type", "")) == "action" and bool(l.get("recast", false)))
	var guard := 0  # 防御夹在中间不触发
	for i in 60:
		if recast.call(logic.act(a, XDB.rec("Skills", 2), a)):
			guard += 1
	_check("edge.guard", guard == 0, guard)
	var fired := 0  # 普攻打倒最后一只之后不追加，也不报错
	for i in 40:
		for k in logic.enemies.size():
			logic.enemies[k].remove_state(1)
			if k > 0:
				logic.enemies[k].add_state(1)
		logic.enemies[0].hp = 1
		if recast.call(logic.act(a, XDB.rec("Skills", 1), logic.enemies[0])):
			fired += 1
	_check("edge.kill_last", fired == 0 and logic.alive(logic.enemies).is_empty(), [fired, logic.alive(logic.enemies).size()])
	var crit := func(ids: Array) -> float:  # ids: [kind, id]
		for k in a.equips.size():
			a.equips[k] = null
		for x in ids:
			var it := XGear.template(x[0], x[1])
			a.equips[a.equip_slots().find(int(it.etypeId))] = it
		a.refresh_passive()
		return float(a.passive_cache().critHarmRi)
	var one: float = crit.call([["weapon", 1739]])
	var two: float = crit.call([["weapon", 1739], ["armor", 3925]])
	# 两条装备爆伤同时在：固定词条合计封 20%，第二条不再加伤害
	var rate := func(ids: Array) -> float:
		crit.call(ids)
		return float(XDamage.calculate(XDB.rec("Skills", 1), a, logic.enemies[0], {"variance": false, "critical": true, "vars": logic.vars(), "battleRound": 1, "tianqi_logic": logic}).get("value")) / float(a.atk)
	var r1: float = rate.call([["armor", 3925]])
	var r2: float = rate.call([["armor", 3925], ["armor", 1763]])
	_check("edge.crit_cap", two > one and absf(r2 - r1) < 0.01, [one, two, r1, r2])
	# 腰带与圆盾的固定减伤相加
	crit.call([["armor", 1085], ["armor", 1094]])
	_check("edge.flat_sum", is_equal_approx(float(a.passive_cache().harmRe.get(1, 0.0)), 900.0), a.passive_cache().harmRe)


## 协调定的 4 件数据：卡面数值和实战读数，开关各自回退
func _data(s: XState) -> void:
	var has := func(i: int, name: String, num: String) -> bool:
		return XTianqiGearCard.build(XGear.template("armor", i)).nums.any(func(n): return str(n.name) == name and (num == "" or str(n.num) == num))
	var shown := func(i: int) -> Array: return XTianqiGearCard.build(XGear.template("armor", i)).nums.map(func(n): return [n.num, n.name])
	_check("data.833.card", has.call(833, "神圣伤害", "+2%"), shown.call(833))
	_check("data.4381.card", has.call(4381, "物理伤害", "+2%"), shown.call(4381))
	# 附录里「真漏了」的 18 件：数值区有对应项、卡面写折算后的数；关掉 T1032 就没有（挡住条目误落到别的调整层）
	var fill := [["armor", 1763], ["armor", 3925], ["armor", 3932], ["armor", 3942], ["armor", 3949], ["armor", 3956], ["armor", 3963], ["armor", 3970], ["armor", 3977], ["armor", 4097],
		["weapon", 1429], ["weapon", 1683], ["weapon", 1739], ["weapon", 1855], ["weapon", 1893], ["weapon", 1086]]
	var card := func(x: Array) -> Dictionary: return XTianqiGearCard.build(XGear.template(x[0], x[1]))
	var num := func(x: Array) -> Array: return card.call(x).nums.map(func(n): return "%s%s" % [n.num, n.name])
	var text := func(x: Array) -> String: return "\n".join(card.call(x).rows.map(func(r): return str(r.text)))
	for on in [true, false]:
		XTianqiBase.TUNE_T1032 = on
		XTianqiSkills.reload_table()
		for x in fill:
			var want := "+10%伤害" if x[1] == 1086 else "+20%爆伤"
			_check("fill.%s.%d.%s" % [x[0], x[1], on], num.call(x).has(want) == on, num.call(x))
	XTianqiBase.TUNE_T1032 = true
	XTianqiSkills.reload_table()
	for x in fill:
		var t: String = text.call(x)
		_check("fill.text.%d" % x[1], RegEx.create_from_string("(爆伤|暴击伤害)\\+(30|40|70|75|300)%").search(t) == null, t)
	# 治疗值两本：卡面写得出数（结算见 xiyou_t1034_flat_heal）；关掉 T1032 就没有
	for on in [true, false]:
		XTianqiBase.TUNE_T1032 = on
		XTianqiSkills.reload_table()
		for x in [[1832, "+750每次主动治疗"], [2675, "+1,250每次主动治疗"]]:
			_check("fill.heal.%d.%s" % [x[0], on], num.call(["armor", x[0]]).has(x[1]) == on, num.call(["armor", x[0]]))
	XTianqiBase.TUNE_T1032 = true
	XTianqiSkills.reload_table()
	_check("fill.1683.harm", num.call(["weapon", 1683]).has("+10%伤害"), num.call(["weapon", 1683]))
	_check("fill.4336.no_field", not str(text.call(["armor", 4336])).contains("邪光领域"), text.call(["armor", 4336]))
	for i in [4472, 4483, 4473, 4486, 7998]:
		_check("mount.no_amp_text.%d" % i, RegEx.create_from_string("(全属性|混沌)伤害\\+").search(text.call(["armor", i])) == null, text.call(["armor", i]))
	_check("data.1094.card", has.call(1094, "每段承伤", "−600"), shown.call(1094))
	_check("data.4336.card", has.call(4336, "爆伤", ""), shown.call(4336))
	print("CHECK data card4336=", shown.call(4336))
	s.map_id = 48  # 17 层（45 级那一档）
	s.party.clear()
	s.battle_slots.clear()
	s.add_actor(4)
	var a: XActor = s.actor(4)
	a.change_level(50)
	var logic := XBattleLogic.new()
	logic.setup(194, s, XBattleRandom.create("0000000000001032"))
	var foe: XEnemy = logic.enemies[0]
	var sk := XDB.rec("Skills", 4029)
	var wear := func(i: int, on: bool) -> void:
		XTianqiBase.TUNE_T1032 = on
		XTianqiSkills.reload_table()
		var it := XGear.template("armor", i)
		var slot: int = a.equip_slots().find(int(it.etypeId))
		for k in a.equips.size():
			a.equips[k] = null
		a.equips[slot] = it
	var cache := func(i: int, on: bool) -> Array:  # [物理固定减伤, 爆伤加成]
		wear.call(i, on)
		a.refresh_passive()
		var c: Dictionary = a.passive_cache()
		return [float(c.harmRe.get(1, 0.0)), float(c.critHarmRi)]
	var taken := func(i: int, on: bool) -> float:  # 走完整结算（含确认后扣的固定减伤）
		wear.call(i, on)
		a.refresh_passive()
		var row: Dictionary = XDamage.calculate(sk, foe, a, {"variance": false, "critical": false, "vars": logic.vars(), "battleRound": 1, "tianqi_logic": logic})
		return XDamage.apply_fixed_mitigation(float(row.get("value", 0)), row)
	var re := [cache.call(1094, false), cache.call(1094, true)]
	_check("data.1094.battle", is_equal_approx(re[1][0] - re[0][0], 600.0), re)
	var hit := [taken.call(1094, false), taken.call(1094, true)]
	_check("data.1094.hit", is_equal_approx(hit[0] - hit[1], 600.0), hit)
	_check("data.4336.no_slot", not XTianqiGear.ORDER.has(int(XGear.template("armor", 4336).etypeId)))  # 灵兽栏启封已撤：装不上，不验实战
	var holy := [XDamage.own_bonus(a, 8)]
	wear.call(833, true)
	holy.append(XDamage.own_bonus(a, 8))
	_check("data.833.battle", is_equal_approx(holy[1] - holy[0], 0.02), holy)
	wear.call(4381, true)
	var phys: float = XDamage.own_bonus(a, 1) - holy[0]
	_check("data.4381.battle", is_equal_approx(XDamage.own_bonus(a, 1), 0.02), XDamage.own_bonus(a, 1))
	print("CHECK data 1094=", re, " 833=", holy, " phys=", phys)
	XTianqiBase.TUNE_T1032 = false
	XTianqiSkills.reload_table()
	_check("data.off", not has.call(1094, "每段承伤", "") and not has.call(4336, "爆伤", ""), [shown.call(1094), shown.call(4336)])
	XTianqiBase.TUNE_T1032 = true
	XTianqiSkills.reload_table()


## 返修 1：追加只打一个活着的敌人、打空不挂、状态有效度、不回 TP、打自己人不触发
func _recasts(logs: Array) -> Array:  # 追加那几下的命中记录
	var at := -1
	for i in logs.size():
		if str(logs[i].get("type", "")) == "action" and bool(logs[i].get("recast", false)):
			at = i
			break
	if at < 0:
		return []
	var sid := int(logs[at].skill.id)  # 只数追加那一招自己的命中：器灵词条之类的附带伤害记成技能 0，不算
	return logs.slice(at).filter(func(l): return str(l.get("type", "")) == "hit" and l.get("skill") is Dictionary and int(l.skill.id) == sid)


func _with_trait(e: XEnemy, code: int, id: int, value: float, body: Callable) -> void:
	var rec: Dictionary = e.data()
	var tr := {"code": code, "dataId": id, "value": value}
	rec.traits.append(tr)
	e.param_mark_dirty()
	body.call()
	rec.traits.erase(tr)
	e.param_mark_dirty()


func _arena(s: XState, actor: int, extra_actor := 0) -> XBattleLogic:
	s.party.clear()
	s.battle_slots.clear()
	for id in [actor, extra_actor]:
		if id > 0:
			s.add_actor(id)
			s.actor(id).change_level(60)
	var logic := XBattleLogic.new()
	logic.setup(3, s, XBattleRandom.create("0000000000001033"))
	for e in logic.enemies:
		var p: Array = []
		for i in 8:
			p.append(e.param(i))
		p[0] = 1e9
		e.zq_ref = {"p": p, "k": 1.0}
		e.hp = e.mhp
	return logic


func _fresh(logic: XBattleLogic) -> void:
	for e in logic.enemies:
		if e.is_state_affected(1):
			e.remove_state(1)
		if e.is_state_affected(12):
			e.remove_state(12)
		e.hp = e.mhp


func _fix1(s: XState) -> void:
	s.flags["tianqi"]["rules"] = 1  # 启封的伙伴只从大厅招募来：测试里放开，才加得进屠苏
	# P1-1 普攻换成打自己的招（屠苏 化武→归形）、普攻打到队友（混乱）：不触发，自己人身上没有碎甲
	var logic := _arena(s, 176, 4)
	var tusu: XActor = s.actor(176)
	var pal: XActor = s.actor(4)
	tusu.equips[0] = XGear.template("weapon", 426)
	pal.equips[0] = XGear.template("weapon", 426)
	tusu.add_state(2681)
	var got := [0, 0, 0]
	for i in 60:
		var logs := logic.act(tusu, XDB.rec("Skills", tusu.attack_skill_id()), tusu)
		got[0] += int(logs.any(func(l): return str(l.get("type", "")) == "action" and int(l.skill.get("id", 0)) == 10301))
		got[1] += _recasts(logs).size()
		tusu.hp = tusu.mhp
		tusu.add_state(2681)
	_check("fix1.self_attack", got[0] > 40 and got[1] == 0 and not tusu.is_state_affected(12), got)
	# 真挂上魅惑（状态 9，必打己方）：60 下都得打在屠苏身上
	logic.actors = [tusu, pal]
	tusu.remove_state(2681)
	var ally := 0
	for i in 60:
		_fresh(logic)
		for u in [tusu, pal]:
			u.hp = u.mhp
		if not pal.is_state_affected(9):
			pal.add_state(9)
		var logs := logic.act(pal, XDB.rec("Skills", pal.attack_skill_id()), logic.enemies[0])
		var hit := logs.filter(func(l): return str(l.get("type", "")) in ["hit", "miss", "evade"])
		ally += int(not hit.is_empty() and hit.all(func(l): return is_same(l.target, tusu)))
		got[2] += _recasts(logs).size()
	_check("fix1.hit_ally", ally == 60 and got[2] == 0 and not tusu.is_state_affected(12) and not logic.enemies.any(func(e): return e.is_state_affected(12)), [ally, got])
	print("CHECK fix1 魅惑打队友=", ally, "/60 触发=", got[2])
	pal.remove_state(9)
	# P1-2 多目标普攻（酒神 剑去，随机 3 名）：一次只追一击、只有一个敌人挂碎甲，优先主目标
	logic = _arena(s, 4)
	var a: XActor = s.actor(4)
	a.equips[0] = XGear.template("weapon", 426)
	a.add_state(120)
	var multi := {"procs": 0, "one": 0, "states": 0, "main": 0}
	for i in 100:
		_fresh(logic)
		var logs := logic.act(a, XDB.rec("Skills", a.attack_skill_id()), logic.enemies[0])
		var rc := _recasts(logs)
		if rc.is_empty():
			continue
		var first = logs.filter(func(l): return str(l.get("type", "")) == "hit")[0].target
		multi.procs += 1
		multi.one += int(rc.size() == 1)
		multi.main += int(is_same(rc[0].target, first))
		multi.states += logic.enemies.filter(func(e): return e.is_state_affected(12)).size()
	_check("fix1.multi", int(XDB.rec("Skills", 1199).scope) == 5 and multi.procs > 15 and multi.one == multi.procs and multi.main == multi.procs and multi.states <= multi.procs and multi.states > 0, multi)
	a.remove_state(120)
	# 主目标被普攻打倒：换一个活着的，随机
	var who := {}
	for i in 100:
		_fresh(logic)
		logic.enemies[0].hp = 1
		var rc := _recasts(logic.act(a, XDB.rec("Skills", 1), logic.enemies[0]))
		for r in rc:
			who[logic.enemies.find(r.target)] = int(who.get(logic.enemies.find(r.target), 0)) + 1
			_check("fix1.retarget_one.%d" % i, rc.size() == 1 and logic.enemies.filter(func(e): return e.is_state_affected(12)).size() <= 1)
	_check("fix1.retarget", not who.has(0) and int(who.get(1, 0)) > 3 and int(who.get(2, 0)) > 3, who)
	# P1-3 状态有效度 0：追加照出、碎甲挂不上；追加打空：不挂
	var e: XEnemy = logic.enemies[0]
	var n := {"rate0": [0, 0], "miss": [0, 0, 0]}
	_with_trait(e, XBattler.TRAIT_STATE_RATE, 12, 0.0, func():
		for i in 60:
			_fresh(logic)
			n.rate0[0] += _recasts(logic.act(a, XDB.rec("Skills", 1), e)).size()
			n.rate0[1] += int(e.is_state_affected(12)))
	_check("fix1.state_rate0", n.rate0[0] > 8 and n.rate0[1] == 0, n.rate0)
	for x in [1, 4]:  # 物理闪避、魔法闪避抬满：追加大多打空，打空的都不挂
		_with_trait(e, 22, x, 5.0, func():
			for i in 60:
				_fresh(logic)
				for r in _recasts(logic.act(a, XDB.rec("Skills", 1), e)):
					if r.missed or r.evaded:
						n.miss[0] += 1
						n.miss[1] += int(e.is_state_affected(12))
					else:
						n.miss[2] += int(e.is_state_affected(12)))
	print("CHECK miss=", n.miss)
	_check("fix1.miss", n.miss[0] > 8 and n.miss[1] == 0, n.miss)
	# P2-2 触发和没触发回的 TP 一样多
	var tp := {}
	for i in 60:
		_fresh(logic)
		a.tp = 0
		var rc := _recasts(logic.act(a, XDB.rec("Skills", 1), e))
		tp["proc" if not rc.is_empty() else "plain"] = [a.tp] if not tp.has("proc" if not rc.is_empty() else "plain") else tp["proc" if not rc.is_empty() else "plain"] + [a.tp]
	_check("fix1.tp", tp.has("proc") and tp.has("plain") and tp.proc.max() == tp.plain.max() and tp.plain.min() == tp.proc.min() and tp.plain.max() > 0, tp)
	# 自动战斗估伤：普攻换成打自己的招时不算碎骨
	_check("fix1.ai", not XTianqiGearBookFx.ai_plan(a, XDB.rec("Skills", 1)).is_empty() and XTianqiGearBookFx.recasts_for(tusu, XDB.rec("Skills", 10301)).is_empty())
	_others(s)


## 总表里别的追加／再施放：放一次，追加那几下不打自己人、单体招只打一个、不回 TP
func _others(s: XState) -> void:
	var rows: Array = XTianqiGearBookFx.ENTRIES.filter(func(e): return str(e.mode) in ["recast", "apply_state"])
	var logic := _arena(s, 4)
	var a: XActor = s.actor(4)
	a.keep_unequippable = true  # 只看追加怎么放，不管这个角色本来穿不穿得上
	for rf in rows + [{"mode": "boming", "id": 0, "fx": "搏命追放", "skills": XTianqiGearBookFx.BOMING_SKILLS}]:
		for k in a.equips.size():
			a.equips[k] = null
		if str(rf.mode) == "boming":
			a.skill_ids.append(XTianqiGearBookFx.JIUJIAN_FOLLOW_PASSIVE)
		else:
			for gid in (rf.get("set_ids", []) if not (rf.get("set_ids", []) as Array).is_empty() else [int(rf.id)]):
				var it := XGear.template(str(rf.kind), int(gid))
				a.equips[a.equip_slots().find(int(it.etypeId))] = it
		a.refresh_passive()
		for sid in rf.skills:
			var sk := XDB.rec("Skills", int(sid))
			var hits: Array = XTianqiGearBookFx.recasts_for(a, sk).filter(func(x): return str(x.mode) != "follow")
			var name := "%s.%d.%d" % [rf.fx, int(rf.id), int(sid)]
			_check("others.on.%s" % name, hits.size() == 1, hits.size())
			if hits.is_empty() or str(hits[0].mode) == "apply_state":
				_check("others.scope.%s" % name, int(sk.scope) in [1, 2, 3, 4, 5, 6], sk.scope)
				print("CHECK others ", name, " 挂状态 主招范围=", sk.scope, " 主招TP=", sk.get("tpGain", 0))
				continue
			var sub := XTianqiGearBookFx.recast_skill(hits[0], sk)
			_fresh(logic)
			a.hp = a.mhp
			a.mp = a.mmp
			a.tp = 100
			var rc := _recasts(logic.act(a, sk, logic.enemies[0]))
			var foes := {}
			for r in rc:
				foes[r.target] = true
			var single: bool = int(sub.scope) == 1
			_check("others.foe_only.%s" % name, not foes.is_empty() and foes.keys().all(func(t): return not t.is_actor()), rc.size())
			_check("others.single.%s" % name, not single or foes.size() == 1, foes.size())
			_check("others.tp.%s" % name, int(sub.get("tpGain", 0)) == 0, sub.get("tpGain", 0))
			print("CHECK others ", name, " 主招范围=", sk.scope, " 追加=", sub.id, " 范围=", sub.scope, " 打到=", foes.size(), " 主招TP=", sk.get("tpGain", 0), " 原招TP=", XDB.rec("Skills", int(sub.id)).get("tpGain", 0))
	a.skill_ids.erase(XTianqiGearBookFx.JIUJIAN_FOLLOW_PASSIVE)
	a.keep_unequippable = false
	for e in XTianqiGearBookFx.ENTRIES:  # 加段那一类：主招不回 TP，或者在 T928 那张「追加段不回 TP」的名单里
		if str(e.mode) == "hits":
			for sid in e.skills:
				_check("others.hits_tp.%s.%d" % [e.fx, int(sid)], int(XDB.rec("Skills", int(sid)).get("tpGain", 0)) == 0 or XActionSequence.GEAR_SEG_SKILLS.has(int(sid)), XDB.rec("Skills", int(sid)).get("tpGain", 0))


## P2-3：开关关掉，数值和卡面字一起回到 T1032 之前
func _rollback() -> void:
	var view := func(k: String, i: int) -> Dictionary: return XTianqiGear.stat_list([XGear.template(k, i)])[0]
	for on in [true, false]:
		XTianqiBase.TUNE_T1032 = on
		XTianqiSkills.reload_table()
		for i in [3925, 3932, 3942, 3949, 3956, 3963, 3970, 3977, 4097]:
			var n := str(view.call("armor", i).note)
			_check("rollback.%d.%s" % [i, on], n.contains("爆伤+20%") == on and n.contains("技能伤+12%") == on and n.contains("爆伤+%d%%" % (70 if i == 4097 else 40)) != on and not n.contains("伤+100%"), n)
		var w := str(view.call("weapon", 1429).note)
		_check("rollback.1429.%s" % on, w.contains("物理伤害+20%，暴击伤害+" + ("20%" if on else "40%")), w)
		w = str(view.call("weapon", 1683).note)
		_check("rollback.1683.%s" % on, w.contains("全元素伤+20%，爆伤+" + ("20%" if on else "75%")) and w.contains("+10%" if on else "+35%"), w)
		for x in [[833, "神圣祷告", "8"], [4381, "畸变(", "1"]]:
			var v: Dictionary = view.call("armor", x[0])
			var ea = v.get("yep", {}).get("elementAmplify")
			var amp: Dictionary = ea if ea is Dictionary else {}
			_check("rollback.%d.%s" % [x[0], on], str(v.note).contains(x[1]) == on and amp.has(x[2]) == on, [v.note, amp])
	XTianqiBase.TUNE_T1032 = true
	XTianqiSkills.reload_table()


func _mid(x: Array) -> float:
	var v := x.duplicate()
	v.sort()
	return 0.0 if v.is_empty() else float(v[v.size() / 2])


func _ready() -> void:
	_main.call_deferred()  # 加伙伴会弹提示条，要等场景进树


func _main() -> void:
	var kit := Kit.new("xiyou_t1032_bone_crush")
	var s: XState = Kit.new_game()
	XState.current = s
	_check("card.line", _card().count(LINE) == 1, _card())
	var drop: Array = XMapTransferScene.fixed_traits(XGear.template("weapon", 426))
	_check("drop.line", drop.count(LINE) == 1 and not drop.any(func(t): return str(t).contains("真实伤害")), drop)
	_check("card.402.gone", not XTianqiGearCard.build(XGear.template("weapon", 402)).rows.any(func(r): return str(r.text).contains("真实伤害")))

	var r := _run(s, 300)
	_check("proc.rate", r.procs > 65 and r.procs < 115, r.procs)
	_check("proc.state", r.states == r.procs and r.stray == 0, [r.states, r.stray])
	var whole := _mid(r.extra) / maxf(1.0, _mid(r.plain))  # 触发那一次「普攻＋追加」÷ 没触发的普攻
	var ratio := whole - 1.0  # 追加一击 ÷ 同条件普攻
	_check("proc.extra_only_25pct", ratio > 0.2 and ratio < 0.3, ratio)
	var armor: int = int(XTianqiGearBookFx.entry_for("weapon", 426).then_state)
	for high in [false, true]:  # 整场总伤害：同一把武器、同一套普攻；碎甲按 3 回合（每回合一次普攻）自己到期
		XTianqiGearBookFx.BONE_CRUSH = false
		var t0 := _total(s, 800, high, false)
		XTianqiGearBookFx.BONE_CRUSH = true
		var t1 := _total(s, 800, high, true)
		var t2 := _total(s, 800, high, false)
		var all := t2 / t0 - 1.0
		var extra_part := t1 / t0 - 1.0
		print("CHECK total high_def=", high, " off=", t0, " extra_only=", extra_part, " armor=", all - extra_part, " all=", all)
		_check("total.extra_gain.%s" % ("high" if high else "low"), all < 0.15 and extra_part > 0.05 and extra_part < 0.1, [all, extra_part])
	_check("total.armor_state", armor == 12, armor)
	_check("state.turns", r.turns.keys() == [3], r.turns)
	var eb := _run(s, 60, true)
	_check("boss.turns", eb.states > 0 and eb.turns.keys() == [2], eb.turns)
	var res := _run(s, 100, true, true)
	_check("resist.earth", res.procs > 0 and res.states == 0, [res.procs, res.states])
	var bare := _run(s, 100, false, false, false)
	_check("bare.none", bare.procs == 0 and bare.states == 0, [bare.procs, bare.states])

	_edges(s)
	_fix1(s)
	_data(s)
	_rollback()
	s.party.clear()
	s.battle_slots.clear()
	s.add_actor(4)
	# 两件 +20% 爆伤同穿：状态页「爆伤加成」写封顶后的 20%，不写相加的 40%
	var sa: XActor = s.actor(4)
	var crit_shown := func(ids: Array) -> Array:
		for k in sa.equips.size():
			sa.equips[k] = null
		for i in ids:
			var it := XGear.template("armor", i)
			sa.equips[sa.equip_slots().find(int(it.etypeId))] = it
		sa.refresh_passive()
		return [XStatusPage.global_bonuses(sa).filter(func(r): return str(r[0]) == "爆伤加成")[0][1], roundi(float(sa.passive_cache().critHarmRi) * 100.0)]
	var none: Array = crit_shown.call([])
	var one: Array = crit_shown.call([3925])
	var two: Array = crit_shown.call([3925, 1763])
	_check("status.crit_real", one[0] == "%d%%" % (none[1] + 20) and two[0] == one[0] and two[1] == none[1] + 40, [none, one, two])
	print("CHECK status 爆伤加成 不穿、一件、两件 [页面, 相加]=", none, one, two)
	crit_shown.call([])
	_check("status.crit_cap", XStatusPage.page_ops(s.actor(4), 1, 612.0).filter(func(o): return str(o[0]) == "text" and str(o[1]) == "装备固有爆伤合计上限 +20%").size() == 1)

	XTianqiGearBookFx.BONE_CRUSH = false
	var off := _run(s, 100)
	_check("off.none", off.procs == 0 and off.states == 0, [off.procs, off.states])
	_check("off.card", not _card().has(LINE), _card())
	XTianqiGearBookFx.BONE_CRUSH = true
	var west := XState.new()
	XState.current = west
	west.add_actor(4)
	_check("west.crit_cap", not XStatusPage.page_ops(west.actor(4), 1, 612.0).any(func(o): return str(o[1]).contains("合计上限")))
	_check("west.none", not XTianqiGearBookFx.on() and XTianqiGearBookFx.entry_for("weapon", 426).is_empty())
	kit.teardown()
	print("CHECK extra_over_plain=", ratio, " procs=", r.procs, " resist=", [res.procs, res.states])
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t1032_bone_crush", "passed": passed, "total": checks.size()}))
	get_tree().quit.call_deferred(0 if passed == checks.size() else 1)
