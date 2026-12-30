extends "res://tests/tools/t928_gear_measure.gd"
## T943 量数（不是测试）：我方挂给敌人的元素承伤接上前后，单人伤害差多少。改前＝FOE_STATE_ELEM 关，改后＝开。
## 每个种子 GAMES 场×10 回合，17 层守层者，弱抗牌清空（一律中性底子）；熟练度满级；敌人幸运压到最低（写 100% 的必挂上，是上限口径）。
## 装备量两种：一直普攻；一直放该系单体招（拿 282 改元素；普攻不带属性的武器吃不到元素承伤）。要靠普攻才挂得上的（4999）每 3 回合一次普攻。
## 招：每 3 回合先放一次挂状态的招，别的回合放该系单体招；被动只学不放。元素 1＝物理。
## XIYOU_MEASURE=1 才跑；T943_PART=gear:0/3、skill:1/4 分段（一段约一分钟）
const ROUNDS := 10
var GAMES := 2  # 招式那半多是必挂，1 场就稳
## [键, 该系]。0＝全系或物理，用普攻
const GEAR := [["armor:2939", 8], ["armor:4288", 2], ["armor:4292", 7], ["armor:4321", 2], ["armor:4536", 2], ["armor:4999", 5], ["weapon:1406", 2], ["weapon:1677", 1], ["weapon:1680", 2], ["weapon:1682", 1],
	["weapon:1708", 2], ["weapon:1736", 8], ["weapon:1833", 2], ["weapon:1843", 2], ["weapon:1891", 8], ["weapon:2003", 2], ["weapon:4002", 2], ["weapon:1063", 9]]
## [招, 放不放（0＝被动，学了就行）, 该系]
const SKILLS := [[2030, 0, 2], [2033, 1, 2], [2058, 1, 2], [2343, 0, 2], [4455, 0, 2], [4540, 0, 2], [4548, 0, 1], [4849, 0, 2], [5107, 0, 2], [5153, 0, 2], [5327, 0, 1], [5328, 0, 2], [5445, 1, 2], [5466, 0, 1],
	[5599, 1, 2], [5621, 1, 3], [5627, 0, 3], [5647, 1, 2], [5670, 1, 2], [5870, 0, 2], [5935, 1, 7], [5997, 0, 1], [6029, 1, 2], [6031, 1, 2], [6032, 1, 2], [7232, 0, 3], [8029, 1, 5], [8036, 1, 7], [8058, 1, 8], [6191, 1, 14, 6211], [5939, 0, 7, 5931]]
## 渡鸦「黑暗侵蚀」：.gd 里写死的，另开能上超强者的难度。[招, 该系]
const RAVEN := [[10124, 2], [10124, 9]]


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
		t.added_params[7] = -1e9
		lg._battle_start_states()
		if a.state_ids.has(2002):
			a.remove_state(2002)  # 三丰（5870）自己不出手，光环给全队：量的是「队友来打」
		if not XStateEffects._reserves.is_empty():
			lg.run_seq_ce_checkpoint()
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
	for k in ["weak", "resist", "immune"]:
		orig[k].clear()
	print("DECK=", JSON.stringify(XTianqiElements.floor_deck(s, 17)))
	var part := OS.get_environment("T943_PART")
	var sl := part.get_slice(":", 1).split("/") if part.contains(":") else PackedStringArray(["0", "1"])
	part = part.get_slice(":", 0)
	a.mastery_levels = {1: XTianqiSkills.mastery_cap(), 282: XTianqiSkills.mastery_cap()}
	if part not in ["skill", "raven"]:
		for r in GEAR.filter(func(x): return GEAR.find(x) % int(sl[1]) == int(sl[0])):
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
			_print(r[0] + " 普攻", it.name, _pair(s, a, null, 0), 0)
			_print(r[0] + " 该系招", it.name, _pair(s, a, a.attack_skill() if r[0] in ["armor:4999", "weapon:1063"] else null, r[1]), r[1])
	if part == "raven":
		_raven()
	elif part != "gear":
		GAMES = 1
		a.change_level(70)
		for i in a.equips.size():
			a.equips[i] = null
		a.param_mark_dirty()
		for r in SKILLS.filter(func(x): return SKILLS.find(x) % int(sl[1]) == int(sl[0])):
			for x in [r[0]] + r.slice(3):
				a.learn_skill(x)
				s.actor(89).learn_skill(x)  # 1622 写死看 89 号
			a.mastery_levels[r[0]] = XTianqiSkills.mastery_cap()
			a.refresh_passive()
			_print("skill:%d" % r[0], XDB.rec("Skills", r[0]).name, _pair(s, a, XDB.rec("Skills", r[0]) if r[1] == 1 else null, r[2]), r[2])
			for x in [r[0]] + r.slice(3):
				a.forget_skill(x)
			a.refresh_passive()
	kit.teardown()
	print('TEST_RESULT={"passed":1,"total":1,"note":"量完"}')
	get_tree().quit.call_deferred(0)


func _print(k: String, name: String, v: Dictionary, e: int) -> void:
	var rate := range(3).map(func(i): return float(v.on[i]) / maxf(1.0, float(v.off[i])))
	rate.sort()
	print("E943=", JSON.stringify({"k": k, "name": name, "elem": e, "off": v.off, "on": v.on, "x": snappedf(rate[1], 0.001)}))


func _raven() -> void:
	GAMES = 1
	var s := XTianqi.start_new_game(3, "lianyu", XTier.ids(XTier.WEAK).slice(0, 3))
	XTianqi.take_pending()
	XState.current = s
	XTianqi._joining = true
	s.add_actor(XRaven.ACTOR)
	XTianqi._joining = false
	s.battle_slots.assign([XRaven.ACTOR, 0, 0, 0, 0].slice(0, s.battle_slots.size()))
	s.map_id = 4
	for k in ["weak", "resist", "immune"]:
		XTianqiElements.floor_deck(s, 17)[k].clear()
	var a: XActor = s.actor(XRaven.ACTOR)
	a.change_level(70)
	for x in a.skills():
		a.mastery_levels[int(x.id)] = XTianqiSkills.mastery_cap()
	a.mastery_levels[282] = XTianqiSkills.mastery_cap()
	print("RAVEN 学会余烬=", XRaven.has(a, XRaven.EMBER), " 出战=", s.battle_members().size())
	for r in RAVEN:
		_print("raven:%d" % r[0], "渡鸦 黑暗侵蚀", _pair(s, a, XDB.rec("Skills", r[0]), r[1]), r[1])
