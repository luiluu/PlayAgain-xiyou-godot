extends Node
## T1032：武器 426 碎骨巨棒在启封的「碎骨」——普通攻击后 30% 追加一击（物理攻击×25%）并附加碎甲（按地系抗性判定，首领 2 回合）。
## 查：卡面与掉落详情、触发几率与追加倍率、碎甲回合、首领减半、地系抗性、没装备和关开关时不出、西游档不认。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const LINE := "「碎骨」　普通攻击后 30% 追加一击（物理攻击×25%），并附加「碎甲」（物理抗性 −10%，3 回合；按目标地系抗性判定，首领身上减为 2 回合）"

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
func _total(s: XState, n: int, high: bool, no_armor: bool) -> float:
	s.party.clear()
	s.battle_slots.clear()
	s.add_actor(4)
	var a: XActor = s.actor(4)
	a.change_level(18)
	var logic := XBattleLogic.new()
	logic.setup(3, s, XBattleRandom.create("0000000000001032"))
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


## 协调定的 4 件数据：卡面数值和实战读数，开关各自回退
func _data(s: XState) -> void:
	var has := func(i: int, name: String, num: String) -> bool:
		return XTianqiGearCard.build(XGear.template("armor", i)).nums.any(func(n): return str(n.name) == name and (num == "" or str(n.num) == num))
	var shown := func(i: int) -> Array: return XTianqiGearCard.build(XGear.template("armor", i)).nums.map(func(n): return [n.num, n.name])
	_check("data.833.card", has.call(833, "神圣伤害", "+2%"), shown.call(833))
	_check("data.4381.card", has.call(4381, "物理伤害", "+2%"), shown.call(4381))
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
		a.hp = a.mhp
		var row: Dictionary = XDamage.calculate(sk, foe, a, {"variance": false, "critical": false, "vars": logic.vars(), "battleRound": 1, "tianqi_logic": logic})
		return float(row.get("value", 0))
	var re := [cache.call(1094, false), cache.call(1094, true)]
	_check("data.1094.battle", is_equal_approx(re[1][0] - re[0][0], 600.0), re)
	var cri := [cache.call(4336, false), cache.call(4336, true)]
	_check("data.4336.battle", cri[1][1] > cri[0][1], cri)
	print("CHECK data hit=", [taken.call(1094, false), taken.call(1094, true)])
	var holy := [XDamage.own_bonus(a, 8)]
	wear.call(833, true)
	holy.append(XDamage.own_bonus(a, 8))
	_check("data.833.battle", is_equal_approx(holy[1] - holy[0], 0.02), holy)
	wear.call(4381, true)
	var phys: float = XDamage.own_bonus(a, 1) - holy[0]
	_check("data.4381.battle", is_equal_approx(XDamage.own_bonus(a, 1), 0.02), XDamage.own_bonus(a, 1))
	print("CHECK data 1094=", re, " 4336=", cri, " 833=", holy, " phys=", phys)
	XTianqiBase.TUNE_T1032 = false
	XTianqiSkills.reload_table()
	_check("data.off", not has.call(1094, "每段承伤", "") and not has.call(4336, "爆伤", ""), [shown.call(1094), shown.call(4336)])
	XTianqiBase.TUNE_T1032 = true
	XTianqiSkills.reload_table()


func _mid(x: Array) -> float:
	var v := x.duplicate()
	v.sort()
	return 0.0 if v.is_empty() else float(v[v.size() / 2])


func _ready() -> void:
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

	_data(s)

	XTianqiGearBookFx.BONE_CRUSH = false
	var off := _run(s, 100)
	_check("off.none", off.procs == 0 and off.states == 0, [off.procs, off.states])
	_check("off.card", not _card().has(LINE), _card())
	XTianqiGearBookFx.BONE_CRUSH = true
	var west := XState.new()
	XState.current = west
	_check("west.none", not XTianqiGearBookFx.on() and XTianqiGearBookFx.entry_for("weapon", 426).is_empty())
	kit.teardown()
	print("CHECK extra_over_plain=", ratio, " procs=", r.procs, " resist=", [res.procs, res.states])
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t1032_bone_crush", "passed": passed, "total": checks.size()}))
	get_tree().quit.call_deferred(0 if passed == checks.size() else 1)
