extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## T849：非天实战抽查（只量不改）。养成、装备、逐回合流程沿用 t438；固定带 147，另三名从本难度队伍里取。
## -- --cases=层:敌群:难度:模式,… [--fight-seeds=3] [--out=]；敌群 0＝本层守层者；难度 xunchang／jianxian／jiusi／lianyu／zhengdao；
## 模式 base（只有主招）／wins（争锋学到的四招）／one（合成后，十场全胜）。每场打印敌人血、胜负、回合、147 各招总伤与最大一次出手。
var cases := []
var fight_seeds := 3


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cases="):
			cases = Array(a.substr(8).split(","))
		elif a.begins_with("--fight-seeds="):
			fight_seeds = int(a.substr(14))
	super._ready()


func _run() -> void:
	for c in cases:
		var p: PackedStringArray = str(c).split(":")
		for i in fight_seeds:
			_one(int(p[0]), int(p[1]), str(p[2]), str(p[3]), 849000 + i)
	get_tree().quit()


func _dmg(logs, by: Dictionary, me) -> float:
	var sum := 0.0
	for l in logs:
		if l is Array:
			sum += _dmg(l, by, me)
		elif l is Dictionary and str(l.get("type", "")) == "hit" and l.get("target") is XEnemy:
			var v := maxf(0.0, float(l.get("shown", {}).get("hp", 0.0))) + float(l.get("hit_extra", 0.0))
			var sid := int(l.get("skill", {}).get("id", 0)) if l.get("skill") is Dictionary else 0
			by[sid] = float(by.get(sid, 0.0)) + v
			sum += v
	return sum


func _one(f: int, troop: int, diff: String, mode: String, sd: int) -> void:
	var tpl: String = {"xunchang": "A", "jianxian": "A", "jiusi": "B", "lianyu": "C", "zhengdao": "D"}[diff]
	var lv := floor_level_cap(f) if f > 30 else preload("res://tests/virtual_player/baseline_dps.gd").level_cap(f)
	var built := _build_d271_state(tpl, diff, {"field": [147, 1, 2, 22], "helper": 101, "roles": ["输出", "输出", "输出", "辅助"]}, f, lv, "war", sd, {})
	var s: XState = built.state
	var a := s.actor(147)
	if mode == "wins":
		for k in [10481, 10484, 10547, 10489]:
			a.learn_skill(k)
	elif mode == "one":
		for k in [10485, 10486, 10487, 10488, 10547, 10546, 10482, 10548]:
			a.learn_skill(k)
	for v in range(1580, 1590):
		if mode == "one" or (mode == "wins" and v % 2 == 0):
			s.set_variable(v, 1)
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	seed(sd + 55555)
	var id := troop
	if id == 0:
		id = int(GUARDIAN[f]) if GUARDIAN.has(f) else int(XGuardianRework.TROOPS[f])
	var logic: XBattleLogic = VPLogic.new()
	RF.arm(s)
	logic.setup(id, s, XBattleRandom.create(str(s.random_master)))
	RF.guard(logic, s)
	logic.auto = true
	_drain(logic, logic.troop_events())
	var foes := logic.enemies.map(func(e): return "%s 血%d 攻%d 魔%d 物防%d" % [e.display_name(), roundi(e.mhp), roundi(e.atk), roundi(e.mat), roundi(e.def)])
	var hp0 := 0.0
	for e in logic.enemies:
		hp0 += e.mhp
	var by := {}
	var best := {}
	var casts := {}
	var done := 0
	for r in max_turns:
		if logic.is_over():
			break
		logic.start_turn()
		logic.take_turn_start_logs()
		var first := true
		for n in 120:
			var u := logic.next_subject()
			_drain(logic, logic.troop_events(u if first else null))
			first = false
			if logic.is_over() or u == null:
				break
			var cmd := [null, null] if logic.take_cleared(u) else logic.decide(u)
			var logs = logic.act(u, cmd[0], cmd[1])
			if u is XActor and int(u.actor_id) == 147 and cmd[0] is Dictionary:
				var sid := int(cmd[0].get("id", 0))
				casts[sid] = int(casts.get(sid, 0)) + 1
				best[sid] = maxf(float(best.get(sid, 0.0)), _dmg(logs, by, u))
			if logic.is_over():
				break
		if not logic.is_over():
			logic.end_turn()
			_drain(logic, logic.troop_events(null, true))
		done += 1
	var left := 0.0
	for e in logic.enemies:
		left += maxf(0.0, e.hp)
	var line := {"floor": f, "troop": id, "diff": diff, "mode": mode, "seed": sd, "lv": lv, "foes": foes, "won": logic.is_won(), "lost": logic.is_lost(), "turns": done,
		"left_pct": roundi(left / maxf(1.0, hp0) * 100), "casts": casts, "dmg": by, "best_cast": best, "best_pct": snappedf(float(best.values().max() if not best.is_empty() else 0.0) / maxf(1.0, hp0) * 100, 0.1)}
	line.merge(RF.row())
	print("T849_FIGHT ", JSON.stringify(line))
	logic.end_battle(0)
