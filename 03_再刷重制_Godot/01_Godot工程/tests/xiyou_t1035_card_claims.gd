extends Node
## T1035：卡面写了、数值没有的 11 件——卡面、真穿上以后的读数和伤害、单件封顶、开关整批退、西游档不变。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
## [类别, 号, 卡面数值区新增项, 新字样, 旧字样, 读数 {名: 值}]
const ROWS := [
	["armor", 3992, "+10%伤害", "爆伤+15%，终伤+10%", "终伤、爆伤+15%", {"bonus": 0.1}],
	["armor", 4020, "+10%伤害", "爆伤+15%，终伤+10%", "终伤、爆伤+15%", {"bonus": 0.1}],
	["armor", 4311, "+12%技能伤害", "+10%，1-45技能伤+12%", "+60%，1-45技能伤+40%", {"A": 0.12, "B": 0.12, "C": 0.12}],
	["armor", 2604, "+12%凡技伤害", "技能伤害+12%", "技能伤害+15%", {"A": 0.12}],
	["armor", 2629, "+12%凡技伤害", "技能伤害+12%", "技能伤害+15%", {"A": 0.12}],
	["weapon", 1663, "+12%技能伤害", "1-45技能伤+12%", "1-45技能伤+45%", {"A": 0.12, "B": 0.12, "C": 0.12}],
	["weapon", 1685, "+12%技能伤害", "爆伤+20%，1-45技能伤+12%", "爆伤+60%，1-45技能伤+60%", {"A": 0.12, "B": 0.12, "C": 0.12}],
	["weapon", 1686, "+12%技能伤害", "爆伤+20%，1-45技能伤+12%", "爆伤+60%，1-45技能伤+60%", {"A": 0.12, "B": 0.12, "C": 0.12}],
	["weapon", 1734, "+12%「碎骨腿」伤害", "碎骨腿伤害+12%", "碎骨腿伤害+100%", {"p452": 0.12, "p454": 0.12, "p501": 0.12, "p568": 0.12}],
	["weapon", 1681, "+4,500每次治疗", "治疗值4500", "", {}],
	["weapon", 92, "", "", "真·神兵", {}],
]
var checks := 0
var passed := 0


func _check(name: String, ok: bool, got = null) -> void:
	checks += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", name, " ", got)


func _tune(on: bool) -> void:
	XTianqiBase.TUNE_T1035 = on
	XTianqiSkills.reload_table()


func _wear(a: XActor, items: Array) -> Dictionary:
	for k in a.equips.size():
		a.equips[k] = null
	for x in items:
		var it := XGear.template(x[0], x[1])
		a.equips[a.equip_slots().find(int(it.etypeId))] = it
	a.refresh_passive()
	return a.passive_cache()


func _read(c: Dictionary) -> Dictionary:
	var out := {"bonus": float(c.globalHarmRi), "crit": float(c.critHarmRi)}
	for t in c.skillTypeDvup:
		out[str(t)] = float(c.skillTypeDvup[t])
	for i in c.skillPass:
		out["p%d" % int(i)] = float(c.skillPass[i].rate)
	return out


func _nums(x: Array) -> Array:
	return XTianqiGearCard.build(XGear.template(x[0], x[1])).nums.map(func(n): return ("%s%s" % [n.num, n.name]).replace("每次主动治疗", "每次治疗"))  # T1034 改的名目，两种都认


func _ready() -> void:
	var kit := Kit.new("xiyou_t1035_card_claims")
	var s: XState = Kit.new_game()
	XState.current = s
	s.map_id = 48
	s.party.clear()
	s.battle_slots.clear()
	s.add_actor(4)
	var a: XActor = s.actor(4)
	a.change_level(80)
	a.keep_unequippable = true
	var logic := XBattleLogic.new()
	logic.setup(194, s, XBattleRandom.create("0000000000001035"))
	var foe: XEnemy = logic.enemies[0]
	var hit := func(sid: int, crit := false) -> float:
		return float(XDamage.calculate(XDB.rec("Skills", sid), a, foe, {"variance": false, "critical": crit, "vars": logic.vars(), "battleRound": 1, "tianqi_logic": logic}).get("value", 0))
	for x in ROWS:
		var id := "%s.%d" % [x[0], x[1]]
		var got := {}
		for on in [false, true]:
			_tune(on)
			var note := str(XTianqiGear.stat_list([XGear.template(x[0], x[1])])[0].note)
			var nums := _nums(x)
			if x[2] != "":
				_check("card.%s.%s" % [id, on], nums.has(x[2]) == on, nums)
			if x[4] != "":
				_check("text.old.%s.%s" % [id, on], note.contains(x[4]) == not on, note)
			if x[3] != "" and x[4] != "":
				_check("text.new.%s.%s" % [id, on], note.contains(x[3]) == on, note)
			_check("card.no_minus.%s.%s" % [id, on], not nums.any(func(n): return str(n).begins_with("−") and not str(n).contains("魔法消耗")), nums)
			got[on] = _read(_wear(a, [x]))
			got["hit%s" % on] = hit.call(452)
		var diff := {}
		for k in got[true]:
			var d: float = got[true][k] - float(got[false].get(k, 0.0))
			if absf(d) > 1e-6:
				diff[k] = d
		_check("battle.%s" % id, diff.size() == x[5].size() and x[5].keys().all(func(k): return is_equal_approx(float(diff.get(k, 0.0)), x[5][k])), [diff, x[5]])
		print("CHECK ", id, " 读数变化=", diff, " 碎骨腿一下 ", got["hitfalse"], " → ", got["hittrue"], " ＝×", snappedf(float(got["hittrue"]) / maxf(1.0, float(got["hitfalse"])), 0.0001))
		if x[1] in [92, 1681]:
			_check("hit.same.%s" % id, is_equal_approx(got["hittrue"], got["hitfalse"]), got)
		else:
			_check("hit.up.%s" % id, absf(got["hittrue"] / got["hitfalse"] - (1.1 if x[5].has("bonus") else 1.12)) < 0.002, got)
	# 同类叠在一起：读数两件相加，结算按固定词条合计封顶（技能 12%、爆伤 20%），第二件不再加
	var pair := [["weapon", 1685], ["armor", 4311]]
	var skill := {}
	for on in [false, true]:
		_tune(on)
		skill[on] = [_read(_wear(a, pair)).get("A", 0.0), hit.call(452)]
	_check("stack.skill", is_equal_approx(skill[true][0], 0.24) and absf(skill[true][1] / skill[false][1] - 1.12) < 0.002, skill)
	var crit_rate := func(items: Array) -> float:
		_wear(a, items)
		return hit.call(452, true) / hit.call(452)
	var cr := [crit_rate.call([]), crit_rate.call([["weapon", 1685]]), crit_rate.call(pair)]
	_check("stack.crit", cr[1] > cr[0] and absf(cr[2] - cr[1]) < 0.002, cr)
	print("CHECK 伏虎拳＋无天的打底裤 技能伤=", skill, " 爆伤倍率=", cr)
	# 桃木宝仗：治疗加成还是原来那么多，没被固定值带歪
	_check("heal.pct", _nums(["weapon", 1681]).has("+30%治疗"), _nums(["weapon", 1681]))
	_check("heal.rate", is_equal_approx(XDamage.own_bonus(_worn(a, ["weapon", 1681]), 10), _heal_off(a)), XDamage.own_bonus(a, 10))
	_tune(true)
	# 92：退役专武，启封给不到，普攻替换那条没被这次的改字顶掉
	_check("retired.92", XTianqiWeaponRework.blocks_gear(s, "weapon", 92))
	_check("retired.92.attack", str(XTianqiGear.stat_list([XGear.template("weapon", 92)])[0].note).contains("<Replace Attack: 10753>"))
	for x in ROWS.slice(0, 10):
		_check("given.%d" % x[1], not XTianqiWeaponRework.blocks_gear(s, x[0], x[1]))
	# 西游档：开关开不开都一样，还是原版备注
	var west := XState.new()
	XState.current = west
	for x in ROWS:
		var n := []
		for on in [false, true]:
			_tune(on)
			n.append(str(XTianqiGear.stat_list([XGear.template(x[0], x[1])])[0].note))
		_check("west.%d" % x[1], n[0] == n[1] and n[0] == str(XGear.template(x[0], x[1]).note) and (x[4] == "" or n[0].contains(x[4])), n[1])
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t1035_card_claims", "passed": passed, "total": checks}))
	get_tree().quit.call_deferred(0 if passed == checks else 1)


func _worn(a: XActor, x: Array) -> XActor:
	_wear(a, [x])
	return a


func _heal_off(a: XActor) -> float:
	_tune(false)
	return XDamage.own_bonus(_worn(a, ["weapon", 1681]), 10)
