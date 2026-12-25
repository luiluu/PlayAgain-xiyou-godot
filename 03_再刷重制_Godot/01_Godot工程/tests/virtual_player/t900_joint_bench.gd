extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【cc·T900】启封养成开关全部打开后的联动实战：四种构筑各打守层者和四骑士，专找失控（不评强弱，强弱归 T890）。只量数，不是专项。
##   --team=0 普攻连击 ｜ 1 召唤追击 ｜ 2 治疗护盾 ｜ 3 弱者词条（按种子和层轮换，59 条都轮得到）
##   --mode=on 现在的默认 ｜ off 养成开关全关（同种子对照）
##   --case=队-开关-敌人血倍数（如 0-on-12；血拉厚是为了打久一点看会不会失控，胜负和回合数不作数）
##   --floors=20,28,36  --seeds=1-4  --out=<json>
## 每人四个词条都给主招（普攻队给普攻），主招练满：等级顶到 13、巅峰效果必开。种子除以 4 余 2、3 的烙印拉满（余 3 正好是死亡线），会发作真换人。
## 看：同一人一回合出手次数、一次行动引出的记录数、护盾／生命上限、TP／MP 越界、打满 60 回合、引擎报错、打完出战栏复原、死期跟着人走。

const FIELDS := [
	{"field": [59, 171, 109, 131], "roles": ["输出", "输出", "输出", "坦克"], "helper": 6},
	{"field": [97, 167, 61, 102], "roles": ["输出", "输出", "输出", "坦克"], "helper": 36},
	{"field": [107, 131, 100, 2], "roles": ["坦克", "坦克", "辅助", "辅助"], "helper": 179},
]
const TURN_CAP := 62

var team := 0
var bench_mode := "on"
var hp_mult := 1.0


class ErrLog extends Logger:
	var errors: Array = []
	var mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		mutex.lock()
		errors.append("%s:%d %s %s %s" % [file.get_file(), line, function, code, rationale])
		mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


class Bench extends VPLogic:
	var ripe_off := false
	var acts := {}       # 本回合每人出手次数
	var max_acts := 0
	var max_acts_who := 0
	var max_logs := 0
	var max_logs_who := [0, 0]
	var max_shield := 0.0
	var max_shield_who := 0
	var bad_res := []
	var swaps := 0
	var fits := {}
	var dmg := {}
	var turns_in := {}
	var pick_ms := 0.0
	var doom_lost := 0
	var dup := 0

	func setup(troop: int, s: XState, random_context: XBattleRandom = null) -> void:
		super(troop, s, random_context)
		if ripe_off and not XTianqiBrand.fight(self).is_empty():
			XTianqiBrand.fight(self)["ripe"] = false

	func start_turn() -> void:
		acts = {}
		super()
		for b in actors:
			turns_in[int(b.actor_id)] = int(turns_in.get(int(b.actor_id), 0)) + 1
		look()

	func decide(b: XBattler) -> Array:
		var t0 := Time.get_ticks_usec()
		var r: Array = super(b)
		if b is XActor:
			pick_ms = maxf(pick_ms, (Time.get_ticks_usec() - t0) / 1000.0)
			var f = XTianqiBrand.fight(self).get("fit_now", {}).get(b)
			if f is Dictionary:
				fits[str(f.kind)] = int(fits.get(str(f.kind), 0)) + 1
		return r

	func act(u: XBattler, skill, target) -> Array:
		var who := int(u.actor_id) if u is XActor else -int(u.enemy_id)
		acts[u] = int(acts.get(u, 0)) + 1
		if acts[u] > max_acts:
			max_acts = acts[u]
			max_acts_who = who
		var before := actors.duplicate()
		var doom := {}
		for b in actors + ([state.helper()] if state.helper() != null else []):
			doom[b] = _doom(b)
		var logs: Array = super(u, skill, target)
		if logs.size() > max_logs:
			max_logs = logs.size()
			max_logs_who = [who, int(skill.get("id", 0)) if skill is Dictionary else 0]
		for i in mini(before.size(), actors.size()):
			if not is_same(before[i], actors[i]):
				swaps += 1
				for b in [before[i], actors[i]]:  # 换人不许把死期弄丢、弄到别人身上
					if b.is_alive() and doom.get(b, false) and not _doom(b):
						doom_lost += 1
		look()
		return logs

	func _doom(b) -> bool:
		var f := XTianqiHorsemen.fight(self)
		return not f.is_empty() and bool(XTianqiHorsemen._mark(f, b).get("doom", false))

	func look() -> void:
		var seen := {}
		for b in actors:
			if seen.has(b):
				dup += 1
			seen[b] = true
			var sh := XBattleEval.shield_points(b, true) / maxf(1.0, b.mhp)
			if sh > max_shield:
				max_shield = sh
				max_shield_who = int(b.actor_id)
			if b.is_alive() and (b.tp < -0.01 or b.mp < -0.01 or b.tp > b.max_tp() + 0.01 or b.mp > b.mmp + 1.0 or is_nan(b.hp) or is_inf(b.hp) or is_nan(b.tp) or is_nan(b.mp)) and bad_res.size() < 5:
				bad_res.append([int(b.actor_id), b.hp, b.mp, b.mmp, b.tp, b.max_tp()])

	func _add(u, v: float) -> void:
		if u is XActor and v > 0.0:
			dmg[int(u.actor_id)] = float(dmg.get(int(u.actor_id), 0.0)) + v

	func _execute_hp_damage(u: XBattler, t: XBattler, value: float, drain: bool) -> float:
		var before := float(t.hp)
		var res := super(u, t, value, drain)
		if t is XEnemy:
			_add(u, before - maxf(0.0, float(t.hp)))
		return res

	func gain_hp(b: XBattler, amount: float) -> void:
		var before := float(b.hp)
		super(b, amount)
		if b is XEnemy and amount < 0.0:
			_add(XImportedBalance.acting_battler(), before - maxf(0.0, float(b.hp)))

	func sequence_gain(t: XBattler, kind: String, value: float, subject: XBattler = null, resources: XResourceContext = null) -> float:
		var before := float(t.hp)
		var res := super(t, kind, value, subject, resources)
		if kind == "HP" and t is XEnemy:
			_add(subject, before - maxf(0.0, float(t.hp)))
		return res


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t900_joint_bench"):
		return
	floors = [20, 28, 36]
	seeds = [1]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
		elif a.begins_with("--team="):
			team = int(a.substr(7))
		elif a.begins_with("--mode="):
			bench_mode = a.substr(7)
		elif a.begins_with("--case="):  # 队-开关-敌人血倍数，云端一条任务一个
			var c := a.substr(7).split("-")
			team = int(c[0])
			bench_mode = c[1]
			hp_mult = float(c[2])
		elif a.begins_with("--floors="):
			floors = Array(a.substr(9).split(",", false)).map(func(x): return int(x))
		elif a.begins_with("--seeds=") or a.begins_with("--seed="):
			var p := a.get_slice("=", 1).split("-")
			seeds = range(int(p[0]), int(p[p.size() - 1]) + 1)
	max_turns = TURN_CAP
	_run.call_deferred()


func _switches(on: bool) -> void:
	XTianqiSkillLevel.ENABLED = on
	XTianqiSkillAffix.ENABLED = on
	XTianqiSkillPeak.ENABLED = on
	XTianqiAttackLine.LEVEL = on
	XSmartAI.o_tianqi_preview_damage = on
	XTianqiBrand.REAL_SWAP = on


## 弱者队：59 条按 4 人一队轮，种子、层不同就换一批
func _weak_team(i: int) -> Dictionary:
	var keys: Array = XTianqiWeakAffix.data().entries.keys().filter(func(k): return bool(XTianqiWeakAffix.entry(k).get("enabled", false)))
	var ids := []
	for n in 5:
		ids.append(int(XTianqiWeakAffix.entry(keys[(i * 4 + n) % keys.size()]).actor))
	return {"field": ids.slice(0, 4), "roles": ids.slice(0, 4).map(func(x): return TB.role_of(x)), "helper": ids[4]}


func _key_of(id: int) -> String:
	for k in XTianqiWeakAffix.data().entries:
		if int(XTianqiWeakAffix.entry(k).actor) == id:
			return k
	return ""


func _dress(a: XActor) -> int:
	var id := int(a.actor_id)
	var main := 1
	if team == 3:
		var key := _key_of(id)
		var e := XTianqiWeakAffix.entry(key)
		for sid in e.get("need", []) + e.get("proj", {}).keys():
			if not XDB.rec("Skills", int(sid)).is_empty() and not a.skill_ids.has(int(sid)) and not e.get("ban", []).has(int(sid)):
				a.learn_skill(int(sid))
		if a.equips[0] is Dictionary and key != "":
			a.equips[0][XTianqiWeakAffix.ITEM_KEY] = {"key": key}
	if team != 0:
		var best := -1.0
		for sid in a.skill_ids:
			var sk := XDB.rec("Skills", int(sid))
			var spec := XTianqiSkills.spec(int(sid))
			if int(sk.get("damage", {}).get("type", 0)) in ([3] if team == 2 else [1, 5]) and int(sk.get("occasion", 3)) in [0, 1]:
				var v := float(spec.get("damage", {}).get("coef", 0.0)) + float(int(spec.get("actor", 0)) == id)
				if v > best:
					best = v
					main = int(sid)
	for sid in a.skill_ids + [1]:
		XSkillMastery.set_level(a, int(sid), 10)
	var given := 0
	for i in range(1, a.equips.size()):
		if given < 4 and a.equips[i] is Dictionary:
			a.equips[i].tianqi_affixes = (a.equips[i].get("tianqi_affixes", []) as Array) + [{"key": "skill_level", "tier": 4, "grade": "normal", "extra": {"actor": id, "skill": main}}]
			given += 1
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	return main


func _brand(a: XActor) -> void:
	XZhenqi.data(a)
	a.zhenqi["brand"] = 10000
	a.zhenqi["brand_realm"] = XTianqiBrand.last_realm()
	a.zhenqi["brand_carved"] = 1


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t900_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE
	XGojo.unlock_override = 1
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t900_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown
	_switches(bench_mode == "on")
	XTianqiSkills.reload_table()
	var log := ErrLog.new()
	OS.add_logger(log)
	var rows := []
	for fi in floors.size():
		var fl := int(floors[fi])
		for sd in seeds:
			_reset_crown_file(crown)
			var ln: String = lines[(int(sd) - 1) % 4]
			var bs := 20261225 + fl * 1000 + int(sd)
			var info: Dictionary = (_weak_team((int(sd) - 1) * floors.size() + fi) if team == 3 else FIELDS[team]).duplicate(true)
			var built := _build_state("C", "lianyu", info, fl, floor_level_cap(fl), ln, bs)
			var s: XState = built.state
			var mains := {}
			var lvs := {}
			for a in s.members():
				mains[str(a.actor_id)] = _dress(a)
				lvs[str(a.actor_id)] = a.skillMasteryLevel(mains[str(a.actor_id)])
				if int(sd) % 4 in [2, 3]:
					_brand(a)
			var slots := str(s.battle_slots)
			var n0 := log.errors.size()
			var L := Bench.new()
			L.ripe_off = int(sd) % 4 in [2, 3]
			var t0 := Time.get_ticks_msec()
			XEnemy.measure_hp_mult = hp_mult
			var r := _fight_d271_floor(s, fl, ln, bs, L)
			XEnemy.measure_hp_mult = 1.0
			var turns := maxi(1, int(r.turns))
			var dpt := {}
			for id in L.turns_in:
				dpt[str(id)] = roundi(float(L.dmg.get(id, 0.0)) / maxi(1, int(L.turns_in[id])))
			var row := {"team": team, "mode": bench_mode, "hpx": hp_mult, "floor": fl, "seed": int(sd), "won": r.won, "lost": r.get("lost", false), "turns": turns, "deaths": r.deaths,
				"left": r.get("enemy_hp_left_pct", 0), "dpt": dpt, "main": mains, "lv": lvs, "max_acts": L.max_acts, "acts_who": L.max_acts_who, "max_logs": L.max_logs,
				"logs_who": L.max_logs_who, "shield": snappedf(L.max_shield, 0.01), "shield_who": L.max_shield_who, "bad_res": L.bad_res, "swaps": L.swaps, "fits": L.fits,
				"dup": L.dup, "doom_lost": L.doom_lost, "slots_back": str(s.battle_slots) == slots, "slots": [slots, str(s.battle_slots)], "errors": log.errors.size() - n0, "err1": log.errors.slice(n0, n0 + 3),
				"aborted": str(r.get("aborted", "")) not in ["", "false"], "ms": [roundi(L.pick_ms), Time.get_ticks_msec() - t0]}
			rows.append(row)
			print("T900J " + JSON.stringify(row))
			if out_path != "":
				var f := FileAccess.open(out_path, FileAccess.WRITE)
				f.store_string(JSON.stringify(rows))
				f.close()
	OS.remove_logger(log)
	_cleanup_crown(crown, prev)
	print("T900J_DONE")
	get_tree().quit.call_deferred(0)
