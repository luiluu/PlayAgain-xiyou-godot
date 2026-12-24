extends "res://tests/virtual_player/t876_boss_bench.gd"
## T908：爱莉、贝吉特、奈叶同种子各打一场守层者（台子照 T876：九死档 B 模板、75 级、队友 13／127／96、助力 71、最多 10 回合）。
## 85、164：old＝在内存里拿掉本单加的那一行，new＝现在。108：none＝忘掉穹极，ai＝智能选招自己决定，first＝第一回合开头先放一次穹极。
## 用法：godot --headless --audio-driver Dummy --path <工程> res://tests/virtual_player/t908_boss_bench.tscn -- --actors=85 [--seeds=1,2] [--floor=28] --out=<json>


class Logic908 extends BenchLogic:
	var mode := ""
	var downs := {"act": 0, "end": 0}  # 我方倒下几人次：行动中／回合末结算
	var casts := {}
	var low := {}
	var _done := false

	func start_turn() -> void:
		super()
		if _done:
			return
		_done = true
		for a in actors:
			if int(a.actor_id) == 108 and mode == "first":
				act(a, XDB.rec("Skills", 5691), a)
			if int(a.actor_id) == 164:
				act(a, XDB.rec("Skills", 10566), a)

	func execute(u: XBattler, skill: Dictionary, target: XBattler = null, forcing := false, streaming := false) -> Array:
		var n := actors.filter(func(a): return a.is_dead()).size()
		var res := super(u, skill, target, forcing, streaming)
		downs.act += maxi(0, actors.filter(func(a): return a.is_dead()).size() - n)
		if u is XActor and int(u.actor_id) == focus_aid:
			casts[str(int(skill.get("id", 0)))] = int(casts.get(str(int(skill.get("id", 0))), 0)) + 1
		return res

	func turn_end_battler(b: XBattler, logs: Array) -> void:
		var n := actors.filter(func(a): return a.is_dead()).size()
		super(b, logs)
		downs.end += maxi(0, actors.filter(func(a): return a.is_dead()).size() - n)


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t908_bench_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t908_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	max_turns = 10
	var rows := []
	for aid in bench_actors:
		for sd in bench_seeds:
			for mode in (["none", "ai", "first"] if aid == 108 else ["old", "new"]):
				var t0 := Time.get_ticks_msec()
				_reset_crown_file(tmp_crown)
				XTianqiSkills.reload_table()
				XTianqiSkills.data()
				if mode == "old":
					XTianqiSkills._states.erase(1306)
					XTianqiSkills._states[2774].erase("end_down")
				var s0 := 20261224 + bench_floor * 100 + int(sd)
				var built := _build_state("B", "jiusi", {"field": [aid] + MATES, "roles": ROLES, "helper": 71}, bench_floor, 75, "war", s0)
				var f: XActor = built.state.actor(aid)
				if mode == "none":
					f.forget_skill(5691)
				var logic := Logic908.new()
				logic.focus_aid = aid
				logic.mode = mode
				var r := _fight_d271_floor(built.state, bench_floor, "war", s0, logic)
				var row := {"actor": aid, "seed": sd, "mode": mode, "won": bool(r.won), "turns": int(r.turns), "focus": roundi(logic.focus_dmg), "team": roundi(logic.team_dmg),
					"down_act": logic.downs.act, "down_end": logic.downs.end, "alive": logic.actors.filter(func(m): return m.is_alive()).size(), "casts": logic.casts, "mhp": roundi(f.mhp), "has": f.knows_skill(5691) if f.has_method("knows_skill") else f.skill_ids.has(5691), "ms": Time.get_ticks_msec() - t0}
				rows.append(row)
				print("T908_BOSS " + JSON.stringify(row))
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify(rows, " "))
		fh.close()
	get_tree().quit.call_deferred(0)
