extends "res://tests/t928_gear_measure.gd"
## T943 量数（不是测试）：我方挂给敌人的元素承伤接上前后，单人伤害差多少。改前＝FOE_STATE_ELEM 关，改后＝开。
## 每个种子 6 场×10 回合，17 层守层者；熟练度满级。装备：穿着放普攻，另放一招带该系元素的单体招（普攻多是物理，吃不到单系的）。
## 招：每 3 回合先放一次挂状态的招（本身有伤害的算进去），别的回合放普攻／该系招；被动（学了开战就挂）只学不放。
## XIYOU_MEASURE=1 才跑；T943_PART=gear／skill 分两半
const ROUNDS := 10
const GAMES := 6
## [键, 该系]。0＝全系或物理，用普攻
const GEAR := [["armor:2939", 8], ["armor:4288", 2], ["armor:4292", 7], ["armor:4321", 0], ["armor:4536", 0], ["armor:4999", 5], ["weapon:1406", 0], ["weapon:1677", 0], ["weapon:1680", 2], ["weapon:1682", 0],
	["weapon:1708", 0], ["weapon:1736", 8], ["weapon:1833", 0], ["weapon:1843", 0], ["weapon:1891", 8], ["weapon:2003", 0], ["weapon:4002", 0]]
## [招, 放不放（0＝被动，学了就行）, 该系]
const SKILLS := [[2030, 0, 0], [2033, 1, 0], [2058, 1, 0], [2343, 0, 0], [4455, 0, 0], [4540, 0, 2], [4541, 0, 3], [4542, 0, 6], [4543, 0, 4], [4544, 0, 5], [4545, 0, 7], [4546, 0, 8], [4547, 0, 9], [4548, 0, 0],
	[4849, 0, 0], [5107, 0, 0], [5153, 0, 0], [5327, 0, 0], [5328, 0, 2], [5329, 0, 3], [5330, 0, 4], [5331, 0, 5], [5332, 0, 6], [5333, 0, 7], [5334, 0, 8], [5335, 0, 9], [5445, 1, 0], [5466, 0, 0], [5599, 1, 0],
	[5621, 1, 3], [5627, 0, 3], [5647, 1, 0], [5670, 1, 0], [5870, 0, 0], [5935, 1, 7], [5997, 0, 0], [6029, 1, 0], [6031, 1, 0], [6032, 1, 0], [7232, 0, 3], [8029, 1, 5], [8036, 1, 7], [8058, 1, 8]]


## 该系的单体招：拿 282 改元素，全系统一，免得招本身不同
func _nuke(e: int) -> Dictionary:
	var sk: Dictionary = XDB.rec("Skills", 282).duplicate(true)
	sk.damage.elementId = e
	return sk


func _fight(s: XState, a: XActor, first, sd: String, e: int) -> int:
	var sum := 0.0
	for g in GAMES:
		for x in a.state_ids.duplicate():
			a.remove_state(x)
		var lg := XBattleLogic.new()
		lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000%02d" % g + sd))
		var t = lg.enemies.filter(func(x): return not x.hidden)[0]
		lg._battle_start_states()
		for i in ROUNDS:
			a.hp = a.mhp
			a.mp = a.mmp
			a.tp = 100.0
			t.hp = t.mhp
			a.cooldowns.clear()
			var use: Dictionary = first if first != null and i % 3 == 0 else (a.attack_skill() if e == 0 else _nuke(e))
			for r in lg.act(a, use, t):
				if r is Dictionary and r.get("type") == "hit" and r.get("target") == t:
					sum += maxf(0.0, float(r.get("hp", 0.0)))
			t.hp = t.mhp
			lg.end_turn()
		lg.end_battle(1)
	return roundi(sum / (GAMES * ROUNDS))


func _pair(s: XState, a: XActor, first, e: int) -> Dictionary:
	var out := {"off": [], "on": []}
	for sd in ["0941", "0942", "0943"]:
		for on in [false, true]:
			XTianqiElements.FOE_STATE_ELEM = on
			out["on" if on else "off"].append(_fight(s, a, first, sd, e))
	XTianqiElements.FOE_STATE_ELEM = true
	return out


func _run() -> void:
	if OS.get_environment("XIYOU_MEASURE") == "":
		print('TEST_RESULT={"passed":1,"total":1,"note":"量数脚本，没设 XIYOU_MEASURE，没有量"}')
		get_tree().quit.call_deferred(0)
		return
	var kit := Kit.new("t943_elem_measure")
	var s := Kit.new_game()
	s.map_id = 4
	var a: XActor = s.actor(int(s.party[0]))
	a.keep_unequippable = true
	var orig := XTianqiElements.floor_deck(s, 17)
	print("DECK=", JSON.stringify(orig))
	var part := OS.get_environment("T943_PART")
	a.mastery_levels = {1: XTianqiSkills.mastery_cap(), 282: XTianqiSkills.mastery_cap()}
	if part != "skill":
		for r in GEAR:
			var it := item_of(r[0])
			a.change_level(maxi(1, shelf_level(r[0])))
			for i in a.equips.size():
				a.equips[i] = null
			var names := a.equip_slots()
			for i in names.size():
				if int(names[i]) == int(it.etypeId):
					a.equips[i] = it
					break
			a.param_mark_dirty()
			a.refresh_passive()
			for x in a.skills():
				a.mastery_levels[int(x.id)] = XTianqiSkills.mastery_cap()
			a.mastery_levels[int(a.attack_skill().id)] = XTianqiSkills.mastery_cap()
			_print(r[0], it.name, _pair(s, a, null, r[1]), r[1])
	if part != "gear":
		a.change_level(70)
		for i in a.equips.size():
			a.equips[i] = null
		a.param_mark_dirty()
		for r in SKILLS:
			a.learn_skill(r[0])
			a.mastery_levels[r[0]] = XTianqiSkills.mastery_cap()
			a.refresh_passive()
			_print("skill:%d" % r[0], XDB.rec("Skills", r[0]).name, _pair(s, a, XDB.rec("Skills", r[0]) if r[1] == 1 else null, r[2]), r[2])
			a.forget_skill(r[0])
			a.refresh_passive()
	kit.teardown()
	print('TEST_RESULT={"passed":1,"total":1,"note":"量完"}')
	get_tree().quit.call_deferred(0)


func _print(k: String, name: String, v: Dictionary, e: int) -> void:
	var rate := range(3).map(func(i): return float(v.on[i]) / maxf(1.0, float(v.off[i])))
	rate.sort()
	print("E943=", JSON.stringify({"k": k, "name": name, "elem": e, "off": v.off, "on": v.on, "x": snappedf(rate[1], 0.001)}))
