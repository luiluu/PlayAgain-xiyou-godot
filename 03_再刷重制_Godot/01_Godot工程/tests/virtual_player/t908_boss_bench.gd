extends "res://tests/virtual_player/t876_boss_bench.gd"
## T908：爱莉、贝吉特、奈叶同种子各打一场守层者（台子照 T876：九死档 B 模板、75 级、队友 13／127／96、助力 71、最多 10 回合）。
## 85、164：old＝在内存里拿掉本单加的那一行，new＝现在。108：none＝忘掉穹极，ai＝智能选招自己决定，first＝第一回合开头先放一次穹极。
## 164 另有 old_rm／new_rm：第 3 回合开头超蓝被解除一次。
## cost＝爱莉每次回合末结算前后队友（不含她）少掉的生命合计，floor＝其中扣到只剩 1 点的人次。
## 用法：godot --headless --audio-driver Dummy --path <工程> res://tests/virtual_player/t908_boss_bench.tscn -- --actors=85 [--seeds=1,2] [--floor=28] --out=<json>


var modes_108: Array = ["none", "ai", "first"]  # --stage2：r2_none／r2_ai／r2_first，只进阶到第二次（没有「全力全開」等第三次进阶的招），穹极的代价才会真的挂上


class Logic908 extends BenchLogic:
	var mode := ""
	var downs := {"act": 0, "end": 0}  # 我方倒下几人次：行动中／回合末结算
	var casts := {}
	var low := {}
	var _done := false
	var cost := 0.0
	var floored := 0
	var min_pct := 1.0
	var stats := {}  # 主角每回合开头的 [最大生命, 魔法上限, 物攻, 物抗, 魔攻, 魔抗, 敏捷, 幸运, 状态…]

	func start_turn() -> void:
		super()
		for a in actors:
			if int(a.actor_id) == focus_aid and turn <= 4:
				stats[str(turn)] = [a.mhp, a.mmp, a.atk, a.def, a.mat, a.mdf, a.agi, a.luk].map(func(v): return roundi(v)) + [a.state_ids.duplicate(), actors.map(func(m): return roundi(m.mhp))]
		if mode.ends_with("_rm") and turn == 3:
			for a in actors:
				if a.state_ids.has(2774):
					_state_remove(a, 2774)
		if _done:
			return
		_done = true
		for a in actors:
			if int(a.actor_id) == 108 and mode.ends_with("first"):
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
		var hp0 := actors.map(func(a): return a.hp)
		super(b, logs)
		if b is XActor and int(b.actor_id) == 85:
			for i in actors.size():
				if actors[i] != b and hp0[i] > 0.0:
					cost += maxf(0.0, hp0[i] - actors[i].hp)
					floored += int(actors[i].hp <= 1.0)
					min_pct = minf(min_pct, actors[i].hp / actors[i].mhp)
		downs.end += maxi(0, actors.filter(func(a): return a.is_dead()).size() - n)


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t908_bench_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t908_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	max_turns = 10
	if OS.get_cmdline_user_args().has("--stage2"):
		modes_108 = ["r2_none", "r2_ai", "r2_first"]
	var rows := []
	for aid in bench_actors:
		for sd in bench_seeds:
			for mode in (modes_108 if aid == 108 else ["old", "new"] if aid == 85 else ["old", "new", "old_rm", "new_rm"]):
				var t0 := Time.get_ticks_msec()
				_reset_crown_file(tmp_crown)
				XTianqiSkills.reload_table()
				XTianqiSkills.data()
				if mode.begins_with("old"):
					XTianqiSkills._states.erase(1306)
					XTianqiSkills._states[2774].erase("end_down")
				var s0 := 20261224 + bench_floor * 100 + int(sd)
				var built := _build_state("B", "jiusi", {"field": [aid] + MATES, "roles": ROLES, "helper": 71}, bench_floor, 75, "war", s0)
				var f: XActor = built.state.actor(aid)
				if mode.begins_with("r2"):
					for r3 in XAdvance.rows().filter(func(x): return int(x.actor) == 108 and int(x.num) == 2):
						for id in r3.learn:
							f.forget_skill(int(id))
					built.state.actor_advance[108] = 2
					f.refresh_passive()
				if mode.ends_with("none"):
					f.forget_skill(5691)
				var logic := Logic908.new()
				logic.focus_aid = aid
				logic.mode = mode
				var r := _fight_d271_floor(built.state, bench_floor, "war", s0, logic)
				var row := {"actor": aid, "seed": sd, "mode": mode, "won": bool(r.won), "turns": int(r.turns), "focus": roundi(logic.focus_dmg), "team": roundi(logic.team_dmg),
					"down_act": logic.downs.act, "down_end": logic.downs.end, "alive": logic.actors.filter(func(m): return m.is_alive()).size(), "cost": roundi(logic.cost), "floor": logic.floored, "min_pct": snappedf(logic.min_pct, 0.001), "casts": logic.casts, "stats": logic.stats, "mhp": roundi(f.mhp), "has": f.knows_skill(5691) if f.has_method("knows_skill") else f.skill_ids.has(5691), "ms": Time.get_ticks_msec() - t0}
				rows.append(row)
				print("T908_BOSS " + JSON.stringify(row))
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify(rows, " "))
		fh.close()
	get_tree().quit.call_deferred(0)
