extends "res://tests/virtual_player/t984_group_b_boss.gd"
## 【cc·T1018】自动战斗选招逐回合记录：首领实战（默认 28 层）里被量的人每次出手前，把会的招逐个记下能不能放、被什么拦、估伤和得分，出手后记实打伤害。
## 只读诊断，不改选招：记录用 XSmartAI._choose(dry) 另算一遍，结果和真正的出手无关。站位按真实地图（28 层 145 号图），不算天平货。
##   --actors=1,95 --floors=28 --seeds=1-3 --out=<jsonl 逐场追加>  --brief 不记逐招（只要总伤，前后对照用）

const MAPS := {28: 145, 29: 144, 30: 146, 31: 148}

var brief := false


class TraceLogic extends BossBench:
	var brief := false
	var log_rows := []
	var stand := 0

	func start_turn() -> void:
		if turn == 0:
			stand = XTianqiSegAlien.floor_of(state)
		super()

	func act(u: XBattler, skill, target) -> Array:
		if brief or not (u is XActor and int(u.actor_id) == focus) or not skill is Dictionary:
			return super(u, skill, target)
		var row := {"t": turn, "tp": roundi(u.tp), "mp": roundi(u.mp), "mmp": roundi(u.mmp), "hp": snappedf(u.hp / maxf(1.0, u.mhp), 0.01), "pick": int(skill.get("id", 0)), "foes": alive(enemies).size(),
			"st": u.state_ids.duplicate(), "c": _cands(u)}
		var before := float(dmg.get(focus, 0.0))
		var logs: Array = super(u, skill, target)
		row["real"] = roundi(float(dmg.get(focus, 0.0)) - before)
		log_rows.append(row)
		return logs

	func _cands(a: XActor) -> Dictionary:
		var out := {}
		XActor.read_begin()
		XEnemy.still_begin()
		var ai := XSmartAI.new(self, a)
		ai._choose(false, false, true)
		var foes: Array = ai.context.get("foes", [])
		var listed := {}
		for s in ai.skill_list():
			listed[int(s.id)] = true
		var ids := {int(a.attack_skill_id()): true}
		for s in a.skills():
			ids[int(s.id)] = true
		var rw: Dictionary = XTianqiSkills.data().get("skills", {})
		for k in rw:
			if rw[k] is Dictionary and int(rw[k].get("actor", 0)) == focus:
				ids[int(k)] = true
		for id in ids:
			var rec := XDB.rec("Skills", int(id))
			if rec.is_empty() or int(rec.get("occasion", 0)) > 1 or XSmartAI.scope_of(rec) == 0:
				continue
			if not listed.has(id) and int(a.attack_skill_id()) != id:
				out[str(id)] = "not_learned" if not a.skill_ids.has(id) else "not_listed"
				continue
			if not ai.legal(rec, false):
				out[str(id)] = _why(a, rec)
				continue
			var ev := ai.valued(rec, false)
			var dr := ai.directed(rec, false)
			var est := ai.total_damage(ev, foes, dr) if int(ev.get("damage", {}).get("type", 0)) in [1, 5] else 0.0
			out[str(id)] = [roundi(est), roundi(float(ai.score_candidate(ev, false, ai.context, dr).score))]
		XEnemy.still_end()
		XActor.read_end()
		return out

	func _why(a: XActor, rec: Dictionary) -> String:
		var id := int(rec.id)
		if not XHangUpAuto.wtype_ok(a, rec):
			return "wtype"
		if a.cooldown_left(id) > 0:
			return "cd%d" % a.cooldown_left(id)
		var c := skill_cost(a, rec)
		if a.mp < float(c.mp):
			return "mp%d" % int(c.mp)
		if a.tp < float(c.tp):
			return "tp%d" % int(c.tp)
		if not can_use(a, rec):
			return "cond"
		return "ce"


func _ready() -> void:
	brief = OS.get_cmdline_user_args().has("--brief")
	if OS.get_cmdline_user_args().has("--old"):  # 改之前的自动战斗
		XTianqiAutoPlan.ON = false
		XTusu.TQ_BACK_TO_ARMS = false
	for x in OS.get_cmdline_user_args():
		if str(x).begins_with("--force="):
			BossBench.force = Callable(preload("res://tests/virtual_player/t1018_force.gd"), str(x).trim_prefix("--force="))
	super()


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1018_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t1018_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown
	if not Array(OS.get_cmdline_user_args()).any(func(x): return str(x).begins_with("--floors=")):
		floors = [28]
	for c in _build_cases():
		for fl in floors:
			for sd in seeds:
				_reset_crown_file(crown)
				var t0 := Time.get_ticks_msec()
				var ln: String = lines[(int(sd) - 1) % 4]
				var bs := 20261229 + int(fl) * 1000 + int(sd)
				var s: XState = _build_state("C", "lianyu", c.tinfo.duplicate(true), int(fl), floor_level_cap(int(fl)), ln, bs).state
				s.map_id = int(MAPS[int(fl)])
				s.set_variable(20, int(fl))
				XTianqiMoney.money(s).erase("scale")
				var L := TraceLogic.new()
				L.focus = int(c.focus)
				L.focus_actor = s.actor(L.focus)
				L.brief = brief
				XTianqiAutoPlan.swapped = 0
				var r := _fight_d271_floor(s, int(fl), ln, bs, L)
				if L.stand != int(fl):
					printerr("T1018_FLOOR_BAD want=%d got=%d" % [int(fl), L.stand])
					get_tree().quit(3)
					return
				var turns := maxi(1, int(r.turns))
				var row := {"a": L.focus, "f": int(fl), "s": int(sd), "turns": int(r.turns), "won": r.won, "left": r.get("enemy_hp_left_pct", 0), "ab": str(r.get("aborted", "")), "dpt": roundi(float(L.dmg.get(L.focus, 0.0)) / turns), "team": roundi(L.total() / turns),
					"heal": roundi(L.heal / turns), "swaps": XTianqiAutoPlan.swapped, "casts": L.casts, "rows": L.log_rows, "ms": Time.get_ticks_msec() - t0}
				var f := FileAccess.open(out_path, FileAccess.READ_WRITE if FileAccess.file_exists(out_path) else FileAccess.WRITE)
				f.seek_end()
				f.store_line(JSON.stringify(row))
				f.close()
				print("T1018|a%d|f%d|s%d|t=%d|dpt=%d|team=%d|sw=%d|ms=%d" % [L.focus, int(fl), int(sd), row.turns, row.dpt, row.team, row.swaps, row.ms])
	_cleanup_crown(crown, prev)
	print("T1018_DONE")
	get_tree().quit.call_deferred(0)
