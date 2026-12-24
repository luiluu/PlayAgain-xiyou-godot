extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【cc·T885】弱者专属卡 5A 的守层者实战（28 层、九死档 B 模板、75 级；台子照 T883）：本人照 t885_policy 固定出招，三名队友和敌人照常自动。
## --only=10,… --seeds=1,2,3 [--floors=28] --out=<json>
const P := preload("res://tests/virtual_player/t885_policy.gd")
const MATES := [13, 127, 96]
const ROLES := ["输出", "坦克", "辅助", "辅助"]
var only: Array = [5, 25, 33, 65, 69, 74, 105]
var bench_seeds: Array = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
var bench_floors: Array = [28]
var _on := false
var trace := false


class BenchLogic extends VPLogic:
	var focus_aid := 0
	var focus_dmg := 0.0
	var pol := ""
	var st := {"casts": {}, "turn": -1}
	var team_dmg := 0.0
	var trace := false
var pol_arg := ""  # --pol=：两边都用这种打法
	var acted := []
	var boss_seen := false
	var order_rows := []  # 每回合首领第一次出手时：[已经出过手的角色数, 场上活着的角色数]

	func _tick_states(b: XBattler, timing: int) -> void:
		var was = b.state_turns.duplicate() if b is XEnemy else null
		super(b, timing)
		if trace and was != null and was.keys().any(func(k): return XTianqiWeakB5A.FROST.has(int(k))):
			print("T885K|%d|timing %d|%s→%s" % [st.turn, timing, str(was), str(b.state_turns)])

	func start_turn() -> void:
		if trace:
			print("T885S|%d|%s" % [int(st.turn) + 1, str(enemies.map(func(e): return [e.state_turns, e.hidden, e.hp > 0]))])
		super()
		st.turn = int(st.turn) + 1
		acted = []
		boss_seen = false

	func decide(u) -> Array:
		if u is XActor:
			if not acted.has(u):
				acted.append(u)
		elif u is XEnemy and u.boss_difficulty_boss and not boss_seen:
			boss_seen = true
			order_rows.append([acted.size(), alive(actors).size()])
		if u is XActor and int(u.actor_id) == focus_aid and brand_forced(u).is_empty() and not XConfusion.confused(u):
			return P.pick(self, u, pol, st)
		return super(u)

	func _execute_hp_damage(u: XBattler, t: XBattler, value: float, drain: bool) -> float:
		var before := float(t.hp)
		var res := super(u, t, value, drain)
		if t is XEnemy and u is XActor:
			var delta := maxf(0.0, before - float(t.hp))
			team_dmg += delta
			if int((u as XActor).actor_id) == focus_aid:
				focus_dmg += delta
		if trace and t is XEnemy and u is XActor and int((u as XActor).actor_id) == focus_aid:
			print("T885T|%d|%s|%.0f|%s|agi %.2f|rate23 %.2f 26 %.2f 10870 %.2f" % [st.turn, str(XTianqiSkills._act_skill), value, str(t.state_ids), t.param_rate(6), state_rate(t, 23), state_rate(t, 26), state_rate(t, 10870)])
			print("T885U|%d|%s|mat %d luk %d agi %d cri %.3f|%s|foe def %d agi %d" % [st.turn, str(XTianqiSkills._act_skill), u.param(4), u.param(7), u.param(6), u.cri, str(u.state_ids), t.param(5), t.param(6)])
		return res

	func _apply_effect(u: XBattler, t: XBattler, eff: Dictionary, r: Dictionary) -> void:
		var before: Array = t.state_ids.duplicate()
		super(u, t, eff, r)
		if trace and int(st.turn) < 3 and int(eff.code) == 21 and t is XEnemy and u is XActor and int((u as XActor).actor_id) == focus_aid:
			print("T885E|%d|%s|eff %d|%s→%s|added %s|v1 %s alive %s hit %s luk %s rw %s suit %s uluk %s tluk %s" % [st.turn, str(r.get("skill", {}).get("id", 0)), int(eff.dataId), str(before), str(t.state_ids), str(r.get("added", [])), eff.value1, t.is_alive(), str(r.get("skill", {}).get("hitType")), str(_luk_rate(u, t)), XTianqiRunewordSigs.blocks_state(t, int(eff.dataId)), XTianqiSuits.blocks_state(t, int(eff.dataId)), u.param(7), t.param(7)])

	func gain_hp(b: XBattler, amount: float) -> void:
		var before := float(b.hp)
		super(b, amount)
		if b is XEnemy and amount < 0.0:
			var act := XImportedBalance.acting_battler()
			if act is XActor:
				var delta := maxf(0.0, before - float(b.hp))
				team_dmg += delta
				if int((act as XActor).actor_id) == focus_aid:
					focus_dmg += delta

	func sequence_gain(t: XBattler, kind: String, value: float, subject: XBattler = null, resources: XResourceContext = null) -> float:
		var before := float(t.hp)
		var res := super(t, kind, value, subject, resources)
		if kind == "HP" and t is XEnemy and subject is XActor:
			var delta := maxf(0.0, before - float(t.hp))
			team_dmg += delta
			if int((subject as XActor).actor_id) == focus_aid:
				focus_dmg += delta
		return res


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t885_weak_boss_bench"):
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
		elif a.begins_with("--only="):
			only = Array(a.substr(7).split(",")).map(func(x): return int(x))
		elif a.begins_with("--seeds="):
			bench_seeds = Array(a.substr(8).split(",")).map(func(x): return int(x))
		elif a.begins_with("--floors="):
			bench_floors = Array(a.substr(9).split(",")).map(func(x): return int(x))
		elif a.begins_with("--pol="):
			pol_arg = a.substr(6)
		elif a == "--trace":  # 逐段打印本人打出的伤害和目标身上的状态
			trace = true
		elif a == "--fix-soul":
			P.soul_fix = true
		elif a.begins_with("--set="):
			P.apply_set(a.substr(6))
	_run.call_deferred()


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t885_bench_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t885_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	max_turns = 12
	var rows := []
	for fl in bench_floors:
		for aid in only:
			for on in [false, true]:
				for pol in [pol_arg if pol_arg != "" else P.BOSS[aid][1 if on else 0]]:
					for sd in bench_seeds:
						_reset_crown_file(tmp_crown)
						var built := _build_state("B", "jiusi", {"field": [aid] + MATES, "roles": ROLES, "helper": 71}, fl, 75, "war", 20261222 + fl * 100 + sd)
						for a in built.state.battle_members():
							if int(a.actor_id) == aid:
								P.dress(a, on, "book")
						var logic := BenchLogic.new()
						logic.focus_aid = aid
						logic.pol = pol
						logic.trace = trace
						var r := _fight_d271_floor(built.state, fl, "war", 20261222 + fl * 100 + sd, logic)
						var row := {"floor": fl, "actor": aid, "on": on, "pol": pol, "seed": sd, "won": bool(r.won), "turns": int(r.turns), "deaths": int(r.deaths),
							"dpt": roundi(logic.focus_dmg / float(maxi(1, int(r.turns)))), "team": roundi(logic.team_dmg / float(maxi(1, int(r.turns)))), "order": logic.order_rows, "casts": logic.st.casts}
						rows.append(row)
						print("T885B " + JSON.stringify(row))
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify(rows))
		fh.close()
	print("T885B_DONE")
	get_tree().quit.call_deferred(0)
