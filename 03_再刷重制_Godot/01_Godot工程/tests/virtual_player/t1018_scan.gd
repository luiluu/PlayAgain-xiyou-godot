extends "res://tests/virtual_player/t1018_cast_trace.gd"
## 【cc·T1018】离线扫名单：启封开放的人 4 个一队打 28 层，按改之前的打法出手，每次出手前另问一遍「新规则会不会换招」，只记不换


class ScanLogic extends BossBench:
	var asked := {}
	var swaps := {}
	var spent := 0

	func act(u: XBattler, skill, target) -> Array:
		if u is XActor and skill is Dictionary and int(skill.get("id", 0)) > 0:
			var id := int(u.actor_id)
			XActor.read_begin()
			XEnemy.still_begin()
			var ai := XSmartAI.new(self, u)
			var best := ai._choose(false, true, true)
			XTianqiAutoPlan.ON = true
			var t0 := Time.get_ticks_usec()
			var alt := XTianqiAutoPlan.pick(ai, best)
			spent = maxi(spent, Time.get_ticks_usec() - t0)
			XTianqiAutoPlan.ON = false
			XEnemy.still_end()
			XActor.read_end()
			asked[id] = int(asked.get(id, 0)) + 1
			if not alt.is_empty():
				var k := "%d→%d" % [int(best.skill.id), int(alt.skill.id)]
				if not swaps.has(id):
					swaps[id] = {}
				swaps[id][k] = int(swaps[id].get(k, 0)) + 1
		return super(u, skill, target)


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1018s_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	XEnemy.force_roll = 100.0
	verbose = false
	XTianqiAutoPlan.ON = false
	var crown := OS.get_cache_dir().path_join("t1018s_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown
	var ids: Array = actors_arg.duplicate()
	if ids.is_empty():
		for tier in [XTier.WEAK, XTier.STRONG, XTier.SUPER]:
			for id in XTianqiSkills.ids(tier, true):
				if not XTianqi._disabled(int(id)) and not ids.has(int(id)):
					ids.append(int(id))
		ids.sort()
	while ids.size() % 4 != 0:
		ids.append(ids[ids.size() % 4 * 7])
	for g in range(int(part[0]), ids.size() / 4, int(part[1])):
		var four: Array = range(4).map(func(i): return int(ids[g + i * (ids.size() / 4)]))
		for sd in seeds:
			_reset_crown_file(crown)
			var ln: String = lines[(int(sd) - 1) % 4]
			var bs := 20261229 + 28000 + int(sd)
			var s: XState = _build_state("C", "lianyu", {"field": four.duplicate(), "roles": ROLES, "helper": HELPER if not four.has(HELPER) else 12}, 28, floor_level_cap(28), ln, bs).state
			s.map_id = 145
			s.set_variable(20, 28)
			XTianqiMoney.money(s).erase("scale")
			var L := ScanLogic.new()
			L.focus = four[0]
			L.focus_actor = s.actor(four[0])
			var r := _fight_d271_floor(s, 28, ln, bs, L)
			print("SCAN|%d|s%d|t%d|asked=%s|swaps=%s|max_us=%d" % [g, int(sd), int(r.turns), JSON.stringify(L.asked), JSON.stringify(L.swaps), L.spent])
	_cleanup_crown(crown, prev)
	print("T1018_DONE")
	get_tree().quit.call_deferred(0)
