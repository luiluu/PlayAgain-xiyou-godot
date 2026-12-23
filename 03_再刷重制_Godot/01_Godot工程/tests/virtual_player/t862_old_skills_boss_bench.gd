extends "res://tests/virtual_player/t850_old_skills_boss_bench.gd"
## T862：剩下的老招改写后的守层者实战，台子和口径跟 T850 那份一样（28 层、九死档 B 模板、75 级），换成本单的人和招。
## 每人三组：没学／学了自己的／再加全队能学到的（九条科技满级、萨麦尔格的祝福、天龙之力、欧皇／非酋之证，全队四人都学）。

const Probe := preload("res://tests/virtual_player/t862_old_skills_probe.gd")
const WHO := [148, 149, 45, 3, 85, 88]
var _arm := ""


func _equip_actor(s: XState, a: XActor, tpl: String, diff: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, forced_set := "") -> Array:
	var ids: Array = []
	if _arm != "没学":
		ids += Probe.LEARN.get(int(a.actor_id), [])
	if _arm == "全拿满":
		ids += Probe.TEAM
	for sid in ids:
		if not a.skill_ids.has(int(sid)):
			a.learn_skill(int(sid))
	a.param_mark_dirty()
	a.refresh_passive()
	return super(s, a, tpl, diff, role, f, lv, rng, qstream, forced_set)


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t862_bench_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t862_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	max_turns = 10
	_teach = []
	for fl in bench_floors:
		for aid in WHO:
			if not only.is_empty() and not only.has(aid):
				continue
			for arm in ["没学", "学了", "全拿满"]:
				if OS.get_cmdline_user_args().has("--team-only") and arm != "全拿满":
					continue
				_arm = arm
				for sd in bench_seeds:
					_reset_crown_file(tmp_crown)
					var built := _build_state("B", "jiusi", {"field": [aid] + MATES, "roles": ROLES, "helper": 71}, fl, 75, "war", 20261223 + fl * 100 + sd)
					var logic := BenchLogic.new()
					logic.focus_aid = aid
					var r := _fight_d271_floor(built.state, fl, "war", 20261223 + fl * 100 + sd, logic)
					print("T862_BOSS " + JSON.stringify({"floor": fl, "actor": aid, "arm": arm, "seed": sd, "won": bool(r.won), "turns": int(r.turns),
						"dpt": roundi(logic.focus_dmg / float(maxi(1, int(r.turns)))), "casts": logic.casts}))
	_cleanup_crown(tmp_crown, prev_crown)
	print("T862_BOSS_DONE")
	get_tree().quit.call_deferred(0)
