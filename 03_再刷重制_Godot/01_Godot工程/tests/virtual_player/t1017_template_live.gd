extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【cc·T1017】模板写了的东西开战后到底生没生效：逐件卸下看人变不变，再读烙印、号卷、秘籍、熟练、种族、助力、货、复活道具的实际状态。只看不量，不是专项。
##   … t1017_template_live.tscn -- [--floors=28,31,36]。每层在真实地图和旧站位（图 0）各看一遍，两边不一样的就是「跟地图、层走」的
const LB := preload("res://tests/virtual_player/ladder_build.gd")


func _print_of(a: XActor) -> Dictionary:
	a.param_mark_dirty()
	a.refresh_passive()
	return {"param": range(8).map(func(i): return roundi(a.param(i))), "x": range(10).map(func(i): return snappedf(a.xparam(i), 0.0001)), "s": range(10).map(func(i): return snappedf(a.sparam(i), 0.0001)),
		"el": range(1, 16).map(func(i): return snappedf(a.element_rate(i), 0.001)), "skills": a.skills().map(func(k): return int(k.id)), "passive": str(a.passive_cache()).hash()}


func _look(lg, s: XState) -> Dictionary:
	var out := {}
	for a in lg.actors:
		var base := _print_of(a)
		var dead := []
		for i in a.equips.size():
			var it = a.equips[i]
			if not it is Dictionary or it.is_empty():
				continue
			a.equips[i] = null
			var off := _print_of(a)
			a.equips[i] = it
			var diff := base.keys().filter(func(k): return str(base[k]) != str(off[k]))
			if diff.is_empty():
				dead.append("%d:%s" % [int(it.get("etypeId", 0)), it.get("name", "")])
		_print_of(a)
		var id := int(a.actor_id)
		out[id] = {"worn": a.equips.filter(func(e): return e is Dictionary and not e.is_empty()).size(), "empty": range(a.equips.size()).filter(func(i): return not (a.equips[i] is Dictionary and not a.equips[i].is_empty())).map(func(i): return a.equip_slots()[i]),
			"no_effect": dead, "brand": snappedf(XTianqiBrand.mult(a, s), 0.001), "realm": XTianqiBrand.realm(a), "trumpet": XTianqiTrumpet.learned(a), "secrets": [XTianqiSecrets.active_ids(a, s).size(), XTianqiSecrets.limit(a, s)], "race": int(XRace.data(s, a).rank),
			"daofa": XTianqiBrandRealm.daofa_learned_count(a), "dealt": XTianqiCombat.dealt_parts(a, s), "taken": XTianqiCombat.taken_parts(a, s), "param": base.param}
	var rev: Array = VPLogic.revive_items_all()
	return {"actors": out, "helper": XTianqiCombat.has_helper(s), "goods": RF.facts(lg, s).goods, "revive": rev.map(func(i): return int(s.items.get(int(i), 0)) if s.items is Dictionary else -1), "grow": XTianqiGrowth.floor_ok(s, lg)}


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1017_tl_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XGojo.unlock_override = 1
	XEnemy.force_roll = 100.0
	verbose = false
	RF.soft = true
	for f in floors:
		for c in [["B", "jiusi"], ["C", "lianyu"], ["D", "zhengdao"], ["ladder", "lianyu"]]:
			var got := []
			for old in [false, true]:
				var s: XState
				if c[0] == "ladder":
					var p := LB.pick_team(c[1], 1017)
					var b := LB.build(int(f), c[1], c[1], p.team, p.helper, 1017)
					s = b.state
					if not b.report.missing.is_empty():
						print("TL_MISSING|", b.report.missing)
				else:
					s = _build_state(c[0], c[1], {"field": [168, 102, 13, 120], "roles": ["输出", "坦克", "辅助", "辅助"], "helper": 6}, int(f), floor_level_cap(int(f)), "war", 1017).state
				if old:
					s.map_id = 0
				XState._become_current(s)
				seed(7)
				var troop := int(XGuardianRework.TROOPS.get(int(f), 0))
				if int(f) == 36:
					XTianqiHorsemen.prepare("war", s, "body")
					troop = int(XTianqiLine.data("war").shell_troop)
				var lg := VPLogic.new()
				lg.setup(troop, s, XBattleRandom.create(str(s.random_master)))
				got.append(_look(lg, s))
				lg.end_battle(2)
			print("TL|%d|%s|%s" % [f, c[0], JSON.stringify(got[0])])
			for k in ["helper", "goods", "revive", "grow"]:
				if str(got[0][k]) != str(got[1][k]):
					print("TLDIFF|%d|%s|%s|real=%s|old=%s" % [f, c[0], k, got[0][k], got[1][k]])
			for id in got[0].actors:
				for k in got[0].actors[id]:
					if str(got[0].actors[id][k]) != str(got[1].actors[id][k]):
						print("TLDIFF|%d|%s|%d.%s|real=%s|old=%s" % [f, c[0], id, k, got[0].actors[id][k], got[1].actors[id][k]])
	print("TL_DONE")
	get_tree().quit()
