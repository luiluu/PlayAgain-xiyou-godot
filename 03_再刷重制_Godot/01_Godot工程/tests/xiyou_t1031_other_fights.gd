extends "res://tests/xiyou_t1031_knight_hit.gd"
## T1031 第 3 条：别的自定义战斗里，敌人出手有没有绕过「扣血之前」的受击脚本。
## 做法：我方全员带免伤（2558），敌人真出手几回合；自己的行动里还能打掉我方血的就是绕过去了。另跑一遍不免伤的，确认这场敌人确实在打人。

const IMMUNE := 2558
const SIX := [454, 470, 570, 577, 584, 647]


func _run() -> void:
	for mode in ["shadow", "survival", "body"]:
		for line in ["war", "death", "famine", "plague"]:
			_probe("%s_%s" % [mode, line], func(s): XTianqiHorsemen.prepare(line, s, mode); return 0)
	_probe("hongjun", func(s): XTianqiSummit.prepare_hongjun(s); return int(XTianqiSummit.data().hongjun.troop))
	for target in [1, 2, 3, 4, 5, 6]:
		_probe("xinmo_%d" % target, func(s):
			var troop := int(XZhenqi.TRIAL_TROOP["心魔"])
			XZhenqi.pending_trial = {"actorId": s.party[0], "target": target, "ref": XZhenqi.trial_ref(s, 1), "kind": "心魔", "troopId": troop, "brand": true}
			return troop)
	for seal in XTianqiQiyin.data().seals:
		_probe("qiyin_" + seal, func(_s): XTianqiQiyinRule.prepare(seal, true, {}); return int(XTianqiQiyin.seal_info(seal).troops[-1]))
	_probe("dragon", func(_s): XTianqiQiyinDragonRun.prepare("jianxian"); return int(XTianqiQiyinDragonRun.fight_info().troop))
	for t in SIX:
		_probe("abyss_%d" % t, func(_s): return t)
	_probe("floor33", func(_s): return int(XGuardianRework.TROOPS[33]))
	_gojo()
	var failed := results.filter(func(r): return not r.passed)
	for r in failed:
		print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t1031_other_fights", "passed": results.size() - failed.size(), "total": results.size()}))
	get_tree().quit(0 if failed.is_empty() else 1)


func _probe(name: String, prep: Callable) -> void:
	var lost := [0.0, 0.0]
	var by := {}
	for i in 2:
		var base := _logic(TROOP)
		var s: XState = base.state
		base.end_battle(0)
		s.flags["tianqi"]["line"] = "war"  # 鸿钧要走上一条线才换得上
		var troop: int = prep.call(s)
		seed(7)
		var lg := XBattleLogic.new()
		lg.setup(troop, s, XBattleRandom.create("31"))
		if i == 0:
			print("场 ", name, " ", lg.alive(lg.enemies).map(func(e): return e.display_name()))
			_check("in_" + name, _inside(name, lg))
		for a in lg.actors:
			a.add_param(0, 90000000.0)
			a.param_refresh()
			a.recover_all()
		for _n in 4:
			if lg.is_over():
				break
			lg.start_turn()
			for e in lg.alive(lg.enemies):
				for a in lg.actors:  # 每次出手前补上：前一个敌人可能把它洗掉
					if i == 1 and not a.state_ids.has(IMMUNE):
						_with(a, IMMUNE, true)
				var d := lg.decide(e)
				if d.is_empty() or d[0] == null or (d[0] as Dictionary).is_empty():
					continue
				var hp0 := lg.actors.map(func(a): return float(a.hp))
				var rows := lg.act(e, d[0], d[1])
				var n := 0.0
				for r in rows:  # 终焉烟火按每人生命扣 5%：机制伤害，本来就不看减伤，不算绕过
					if name == "hongjun" and r is Dictionary and str(r.get("type", "")) == "regen":
						n -= float(r.get("hp", 0.0))
				for k in mini(hp0.size(), lg.actors.size()):
					n += maxf(0.0, hp0[k] - float(lg.actors[k].hp))
				lost[i] += n
				if i == 1 and n > 0.0:
					by["%s %s" % [d[0].get("id", 0), d[0].get("name", "")]] = [roundi(n), lg.actors.map(func(a): return a.state_ids.has(IMMUNE))]
			lg.end_turn()
		lg.end_battle(0)
	_check("immune_" + name, float(lost[0]) > 0.0 and float(lost[1]) == 0.0, [lost, by])
	print("探 ", name, " 不免伤掉 ", roundi(lost[0]), "，免伤掉 ", roundi(lost[1]), " ", by)


## 真进了那个模式（不是退回同一个敌群的普通战）
func _inside(name: String, lg: XBattleLogic) -> bool:
	if name.begins_with("qiyin") or name == "dragon":
		return XTianqiQiyinRule.active(lg)
	if name.begins_with("xinmo"):
		return not XTianqiXinmoTraits.fight(lg).is_empty()
	if name == "hongjun":
		return XTianqiSummit.last_was_hongjun()
	return XTianqiHorsemen.active(lg) == (name.split("_")[0] in ["shadow", "survival", "body"])


## 五条悟试炼第二场：领域的必中斩击不走招式，回合末直接落
func _gojo() -> void:
	var out := []
	for immune in [false, true]:
		var base := _logic(TROOP)
		var s: XState = base.state
		base.end_battle(0)
		s.actor(180)
		XTianqiGojoTrial.begin(s, 2)
		XTianqiGojoTrial.prepare(2)
		var lg := XBattleLogic.new()
		lg.setup(int(XTianqiGojoTrial.data().troop), s)
		if not XTianqiGojoTrial.active(lg):
			_check("gojo_active", false, "没开起来")
			return
		var f := XTianqiGojoTrial.fight(lg)
		f.gojo.add_param(0, 90000000.0)
		f.gojo.param_refresh()
		f.gojo.recover_all()
		if immune:
			_with(f.gojo, IMMUNE, true)
		f.domain = 2
		var hp: float = f.gojo.hp
		XTianqiGojoTrial.end_round(lg)
		out.append(hp - f.gojo.hp)
		lg.end_battle(0)
	_check("immune_gojo_slash", out[0] > 0.0 and out[1] == 0.0, out)
	print("探 五条悟试炼·领域斩击 ", out)
