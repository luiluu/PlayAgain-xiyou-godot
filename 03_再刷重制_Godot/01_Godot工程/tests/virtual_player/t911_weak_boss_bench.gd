extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【cc·T911】弱者专属卡 3B 的守层者实战（28 层、九死档 B 模板、75 级；台子照 t885_weak_boss_bench）：本人照 t911_policy 固定出招，三名队友和敌人照常自动。
## --only=9,… --seeds=1,2,3 [--floors=28] --out=<json>
const P := preload("res://tests/virtual_player/t911_policy.gd")
const MATES := [13, 127, 96]
const ROLES := ["输出", "坦克", "辅助", "辅助"]
var only: Array = [9, 27, 35, 39, 54, 89]
var bench_seeds: Array = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
var bench_floors: Array = [28]
var _on := false
var pol_arg := ""  # --pol=：两边都用这种打法


## 战报里的话 → 记录用的键（云端结果只留编号、数字和英文键）
const WORDS := {"承受「": "bear", "必定碎甲": "crush", "还以颜色": "rage", "将护盾交予": "give", "护盾击破": "repay", "沙和尚 反扑": "counter", "补放「流沙乱舞」": "late", "接过": "take", "震碎": "shatter", "即兴开唱": "song", "压轴开唱": "encore"}


class BenchLogic extends VPLogic:
	var focus_aid := 0
	var focus_dmg := 0.0
	var fired := {}
	var pol := ""
	var st := {"casts": {}, "turn": -1}
	var team_dmg := 0.0
	var acted := []
	var boss_seen := false
	var order_rows := []  # 每回合首领第一次出手时：[已经出过手的角色数, 场上活着的角色数]

	func start_turn() -> void:
		super()
		st.turn = int(st.turn) + 1
		acted = []
		boss_seen = false

	## 各条实际触发几次：看战报
	func note(logs: Array) -> Array:
		for l in logs:
			if l is Dictionary and l.get("type") == "battle_text":
				for k in WORDS:
					if str(l.text).contains(k):
						fired[WORDS[k]] = int(fired.get(WORDS[k], 0)) + 1
			elif l is Dictionary and l.get("type") == "action" and l.get("user") is XActor and int(l.user.actor_id) == focus_aid and int(l.skill.id) in [5930, 1114, 1108, 386]:
				var a := "act%d" % int(l.skill.id)
				fired[a] = int(fired.get(a, 0)) + 1
		return logs

	## 本人被敌人那一根打中：总次数、当时唱不出来的次数（封技、不能动、混乱）
	func apply(u: XBattler, skill: Dictionary, t: XBattler) -> Dictionary:
		if u is XEnemy and t is XActor and int(t.actor_id) == focus_aid:
			fired["struck"] = int(fired.get("struck", 0)) + 1
			if not XTianqiWeakB3B.can_sing(self, t):
				fired["struck_mute"] = int(fired.get("struck_mute", 0)) + 1
		var had: Array = t.state_ids.duplicate()
		var hp0 := float(t.hp)
		var res := super(u, skill, t)
		if int(skill.get("id", 0)) == 5930 and not XBattleLogic.is_item(skill):  # T1029：说唱实回的生命占上限百分比，全队累计
			fired["song_n"] = int(fired.get("song_n", 0)) + 1  # 唱到几人次
			fired["song_heal"] = snappedf(float(fired.get("song_heal", 0.0)) + maxf(0.0, float(t.hp) - hp0) / t.mhp * 100.0, 0.1)
			var dose := snappedf(absf(XTianqiSkills._formula(u, t, skill)) / t.mhp * 100.0, 0.1)  # 唱出的量：结算公式算出的每人次回复占上限 %，溢出也算
			fired["song_dose"] = float(fired.get("song_dose", 0.0)) + dose
			var k := "song_t%d" % turn
			fired[k] = fired.get(k, []) + [[int(t.actor_id), dose]]
		if u is XEnemy and t is XActor:  # 敌人给我方新挂上的状态号
			for id in t.state_ids:
				if not had.has(id):
					fired["st%d" % id] = int(fired.get("st%d" % id, 0)) + 1
		return res

	var cur := 0  # 正在放的招（别人的记 0）

	func act(u: XBattler, skill, target) -> Array:
		cur = int(skill.get("id", 0)) if skill is Dictionary and u is XActor and int(u.actor_id) == focus_aid else 0
		var out := note(super(u, skill, target))
		cur = 0
		return out

	func hurt_by(delta: float) -> void:  # 本人伤害按放的哪一招记（回合末、别人行动里打出的记在 0）
		var k := "dmg%d" % cur
		fired[k] = roundi(float(fired.get(k, 0)) + delta)

	func end_turn() -> Array:
		return note(super())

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
				hurt_by(delta)
		return res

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
					hurt_by(delta)

	func sequence_gain(t: XBattler, kind: String, value: float, subject: XBattler = null, resources: XResourceContext = null) -> float:
		var before := float(t.hp)
		var res := super(t, kind, value, subject, resources)
		if kind == "HP" and t is XEnemy and subject is XActor:
			var delta := maxf(0.0, before - float(t.hp))
			team_dmg += delta
			if int((subject as XActor).actor_id) == focus_aid:
				focus_dmg += delta
				hurt_by(delta)
		return res


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t911_weak_boss_bench"):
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
		elif a.begins_with("--set="):
			P.apply_set(a.substr(6))
	_run.call_deferred()


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t911_bench_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t911_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	max_turns = 12
	var rows := []
	for fl in bench_floors:
		for aid in only:
			for on in [false, true]:
				for pol in ([pol_arg] if pol_arg != "" else P.KITS_B[aid].on):
					for sd in bench_seeds:
						_reset_crown_file(tmp_crown)
						var built := _build_state("B", "jiusi", {"field": [aid] + MATES, "roles": ROLES, "helper": 71}, fl, 75, "war", 20261222 + fl * 100 + sd)
						for a in built.state.battle_members():
							if int(a.actor_id) == aid:
								P.dress(a, on, "book")
						var logic := BenchLogic.new()
						logic.focus_aid = aid
						logic.pol = pol
						var r := _fight_d271_floor(built.state, fl, "war", 20261222 + fl * 100 + sd, logic)
						var row := {"floor": fl, "actor": aid, "on": on, "pol": pol, "seed": sd, "won": bool(r.won), "turns": int(r.turns), "deaths": int(r.deaths),
							"dpt": roundi(logic.focus_dmg / float(maxi(1, int(r.turns)))), "team": roundi(logic.team_dmg / float(maxi(1, int(r.turns)))), "order": logic.order_rows, "casts": logic.st.casts, "fired": logic.fired}
						rows.append(row)
						print("T911B " + JSON.stringify(row))
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify(rows))
		fh.close()
	print("T911B_DONE")
	get_tree().quit.call_deferred(0)
