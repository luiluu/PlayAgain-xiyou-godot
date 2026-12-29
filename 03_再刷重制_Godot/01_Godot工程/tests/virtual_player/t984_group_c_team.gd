extends "res://tests/virtual_player/t867_boss_bench.gd"
## 【小A·T984】全员重量 · 组 C 台子（队友增益与御天光环组队台＋批 3B 六人戴/不戴含迪昂减益靶与虎姐受击台＋T949 深渊六式 5 人对照＋三敌群攻代表）。
## 复用 t867_boss_bench / t911_policy / t949 口径，不改游戏逻辑。
## 参数：--suite=ally|b3b|abyss6|aoe3（逗号分隔，默认全部） --seed=1 --turns=10 --allow-pre-merge --out=<json>

const PF := preload("res://tests/virtual_player/t984_preflight.gd")
const CT := preload("res://tests/virtual_player/c_tier.gd")
const P3B := preload("res://tests/virtual_player/t911_policy.gd")

const B3B_ACTORS := [9, 27, 35, 39, 54, 89]
const ABYSS6_FIVE := [96, 177, 107, 152, 178]  # 小毒／璇／岩王爷／北凉柿子／粉红妖精
const AOE3_REPS := [108, 168, 169, 170, 171, 172, 174, 179]

var suites := ["ally", "b3b", "abyss6", "aoe3"]
var allow_pre_merge := false
var seed_num := 1
var c_turns := 8


class TeamBench extends Bench:
	var max_acts_per_turn := 0
	var _turn_acts := {}
	var guard_mates := false

	func start_turn() -> void:
		_turn_acts.clear()
		super()

	func auto_battle_action(a: XActor) -> Array:
		if guard_mates and focus > 0 and int(a.actor_id) != focus:
			return [XDB.rec("Skills", GUARD_SKILL), a]
		return super(a)

	func act(u: XBattler, skill, target) -> Array:
		var k := int(u.actor_id) if u is XActor else -int(u.enemy_id)
		_turn_acts[k] = int(_turn_acts.get(k, 0)) + 1
		max_acts_per_turn = maxi(max_acts_per_turn, int(_turn_acts[k]))
		return super(u, skill, target)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--suite="):
			suites = Array(a.substr(8).split(",", false))
		elif a == "--allow-pre-merge":
			allow_pre_merge = true
		elif a.begins_with("--seed="):
			seed_num = int(a.substr(7))
		elif a.begins_with("--turns="):
			c_turns = int(a.substr(8))
	super()


func _dummy_fight(s: XState, n_foes: int, sd: int, turns_n: int, foe_attacks := false, foe_debuff := false, guard_mates := false, focus_aid := 0) -> Dictionary:
	XState._become_current(s)
	for m in s.members():
		m.recover_all()
	seed(sd)
	var L := TeamBench.new()
	L.focus = focus_aid if focus_aid > 0 else int(s.members()[0].actor_id)
	L.guard_mates = guard_mates
	L.setup(CT.dummy_troop(n_foes), s, XBattleRandom.create(XRandomStream.hex64(sd)))
	L.auto = true
	var ds: Array = L.alive(L.enemies).slice(0, n_foes)
	for e in L.enemies:
		if not ds.has(e):
			e.hp = 0.0
			e.add_state(1)
	for d in ds:
		# 用 31 层守层者正常血量量级（5e7），避免 1e11 血量放大百分比生命扣血
		d.add_param(0, 5e7 - float(d.param(0)))
		K._pin_def(d)
		d.add_param(2, 2000.0 - float(d.param(2)))
		d.add_param(4, 2000.0 - float(d.param(4)))
		d.param_mark_dirty()
		d.param_refresh()
		d.hp = d.mhp
	_drain(L, L.troop_events())
	for r in turns_n:
		for d in ds:
			d.hp = d.mhp
			if foe_debuff:
				# 迪昂（27）减益敌靶：挂中毒/降防等负面状态
				for sid in [4, 29, 30]:
					if not d.state_ids.has(sid):
						d.add_state(sid)
		for m in L.actors:
			if m.is_alive():
				m.hp = m.mhp
				m.mp = m.mmp
		L.start_turn()
		L.take_turn_start_logs()
		_drain(L, L.troop_events())
		for _st in 60:
			if L.is_over():
				break
			var u = L.next_subject()
			if u == null:
				break
			if u is XActor:
				var p := L.auto_battle_action(u)
				L.act(u, p[0], p[1])
				_drain(L, [])
			elif foe_attacks:
				L.act(u, XDB.rec("Skills", 1), L.actors[0])
				_drain(L, [])
		if L.is_over():
			break
		L.end_turn()
		_drain(L, L.troop_events(null, true))
	var aborted := "" if (L.aborted == null or (L.aborted is bool and not L.aborted)) else str(L.aborted)
	var focus_dmg := float(L.dmg.get(L.focus, 0.0))
	var team_dmg := L.total()
	var max_a := L.max_acts_per_turn
	L.end_battle(0)
	return {"focus_dpt": roundi(focus_dmg / maxi(1, turns_n)), "team_dpt": roundi(team_dmg / maxi(1, turns_n)), "max_acts": max_a, "aborted": aborted, "err": ""}


func _run_ally(crown: String) -> Array:
	var out := []
	# 1) 白色恶魔（108）队友增益组队台 vs 无 108 对照；2) 麒麟啸风甲御天光环（A134）戴 vs 不戴
	for pair in [["nanoha_aura", [1, 108, 13, 120], [1, 102, 13, 120], 0], ["qilin_aura", [1, 102, 13, 120], [1, 102, 13, 120], 134]]:
		var res := {}
		for tag in ["off", "on"]:
			_reset_crown_file(crown)
			var field: Array = pair[1] if tag == "on" else pair[2]
			var bs := 20261229 + seed_num * 37
			var s: XState = _build_state("C", "lianyu", {"field": field, "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", bs).state
			if int(pair[3]) > 0 and tag == "on":
				var carrier := s.actor(field[1])
				var it := XGear.template("armor", int(pair[3]))
				var slot := carrier.equip_slots().find(int(it.get("etypeId", 4)))
				if slot >= 0:
					carrier.equips[slot] = it
					carrier.param_mark_dirty()
					carrier.refresh_passive()
			res[tag] = _dummy_fight(s, 1, bs, c_turns, false, false)
		var ratio := snappedf(float(res.on.team_dpt) / maxf(1.0, float(res.off.team_dpt)), 0.001)
		out.append({"suite": "ally", "case": pair[0], "seed": seed_num, "on_team_dpt": res.on.team_dpt, "off_team_dpt": res.off.team_dpt, "ratio": ratio, "max_acts": maxi(int(res.on.max_acts), int(res.off.max_acts)), "aborted": res.on.aborted if res.on.aborted != "" else res.off.aborted, "err": ""})
	return out


func _run_b3b(crown: String) -> Array:
	var out := []
	var list: Array = B3B_ACTORS.filter(func(x): return actors_arg.has(int(x))) if not actors_arg.is_empty() else B3B_ACTORS.duplicate()
	if list.is_empty():
		list = [27, 89]
	for aid in list:
		var res := {}
		for on in [false, true]:
			_reset_crown_file(crown)
			var mates := MATES.map(func(m): return m if m != int(aid) else 12)
			var bs: int = 20261229 + int(aid) * 13 + seed_num
			var s: XState = _build_state("C", "lianyu", {"field": [aid] + mates, "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", bs).state
			P3B.dress(s.actor(aid), on, "")
			# 27 迪昂走减益靶，89 虎姐走受击公共事件台
			res[on] = _dummy_fight(s, 1, bs, c_turns, int(aid) == 89, int(aid) == 27, true, int(aid))
		var ratio := snappedf(float(res[true].focus_dpt) / maxf(1.0, float(res[false].focus_dpt)), 0.001)
		out.append({"suite": "b3b", "actor": aid, "seed": seed_num, "on_dpt": res[true].focus_dpt, "off_dpt": res[false].focus_dpt, "ratio": ratio, "debuff_target": aid == 27, "hit_target": aid == 89, "aborted": res[true].aborted if res[true].aborted != "" else res[false].aborted, "err": ""})
	return out


func _run_abyss6(crown: String) -> Array:
	var out := []
	var arts: Array = XTianqiAbyssSix.data().get("arts", [])
	for aid in ABYSS6_FIVE:
		_reset_crown_file(crown)
		var bs: int = 20261229 + int(aid) * 19 + seed_num
		var mates := MATES.map(func(m): return m if m != int(aid) else 12)
		var s: XState = _build_state("B", "jiusi", {"field": [aid] + mates, "roles": ROLES, "helper": HELPER}, 25, XTianqiDrop.level_of(25), "war", bs).state
		XState._become_current(s)
		var a := s.actor(aid)
		# 量原招最佳单次 vs 深渊六式（强化满）最佳单次
		var best_own := 0.0
		var best_own_id := 0
		for sid in a.skill_ids.duplicate():
			var sk := XDB.rec("Skills", int(sid))
			if not XTianqiSkills.spec(int(sid)).has("damage") or not XSmartAI.for_opponent(sk):
				continue
			var d := _one_cast(s, a, sk, bs)
			if d > best_own:
				best_own = d
				best_own_id = int(sid)
		var best_six := 0.0
		var best_six_id := 0
		for art in arts:
			var sid := int(art.book[1])
			var bid := int(art.boost[1])
			a.learn_skill(sid)
			a.learn_skill(bid)
			var d := _one_cast(s, a, XDB.rec("Skills", sid), bs)
			if d > best_six:
				best_six = d
				best_six_id = sid
		out.append({"suite": "abyss6", "actor": aid, "seed": seed_num, "own_best": roundi(best_own), "own_skill": best_own_id, "six_best": roundi(best_six), "six_skill": best_six_id, "ratio": snappedf(best_six / maxf(1.0, best_own), 0.001), "aborted": "", "err": ""})
	return out


func _one_cast(s: XState, a: XActor, sk: Dictionary, sd: int) -> float:
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(1), s, XBattleRandom.create(XRandomStream.hex64(sd)))
	var e = lg.enemies[0]
	e.add_param(0, 1e11)
	K._pin_def(e)
	e.hp = e.mhp
	a.recover_all()
	a.tp = 100.0
	a.cooldowns.clear()
	var sum := 0.0
	for r in lg.act(a, sk, e):
		if r is Dictionary and str(r.get("type", "")) == "hit" and r.get("target") is XEnemy:
			sum += maxf(0.0, float(r.get("hp", 0.0)))
	lg.end_battle(0)
	return sum


func _run_aoe3(crown: String) -> Array:
	var out := []
	var list: Array = actors_arg if not actors_arg.is_empty() else AOE3_REPS.duplicate()
	for aid in list:
		var bs: int = 20261229 + int(aid) * 29 + seed_num
		var mates := MATES.map(func(m): return m if m != int(aid) else 12)
		_reset_crown_file(crown)
		var s1: XState = _build_state("C", "lianyu", {"field": [int(aid)] + mates, "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", bs).state
		var r1 := _dummy_fight(s1, 1, bs, c_turns, false, false, true, int(aid))
		_reset_crown_file(crown)
		var s3: XState = _build_state("C", "lianyu", {"field": [int(aid)] + mates, "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", bs).state
		var r3 := _dummy_fight(s3, 3, bs, c_turns, false, false, true, int(aid))
		out.append({"suite": "aoe3", "actor": int(aid), "seed": seed_num, "dpt_1": r1.focus_dpt, "dpt_3": r3.focus_dpt, "aoe_ratio": snappedf(float(r3.focus_dpt) / maxf(1.0, float(r1.focus_dpt)), 0.001), "aborted": r3.aborted if r3.aborted != "" else r1.aborted, "err": ""})
	return out


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t984_c_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t984_c_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown

	_reset_crown_file(crown)
	var probe_s: XState = _build_state("C", "lianyu", {"field": [1, 102, 13, 120], "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", 20261229).state
	XState._become_current(probe_s)
	var pf := PF.enforce(probe_s, allow_pre_merge, "group_c")
	if not bool(pf.ok) and not allow_pre_merge:
		_cleanup_crown(crown, prev)
		if out_path != "":
			var fh := FileAccess.open(out_path, FileAccess.WRITE)
			if fh != null:
				fh.store_string(JSON.stringify({"group": "C", "suites": suites, "preflight": pf, "rows": [], "err": "preflight_failed"}, " "))
				fh.close()
		get_tree().quit.call_deferred(2)
		return

	var rows := []
	if suites.has("ally"):
		var r := _run_ally(crown)
		rows.append_array(r)
		print("T984_C_SUB|ally|%d" % r.size())
	if suites.has("b3b"):
		var r := _run_b3b(crown)
		rows.append_array(r)
		print("T984_C_SUB|b3b|%d" % r.size())
	if suites.has("abyss6"):
		var r := _run_abyss6(crown)
		rows.append_array(r)
		print("T984_C_SUB|abyss6|%d" % r.size())
	if suites.has("aoe3"):
		var r := _run_aoe3(crown)
		rows.append_array(r)
		print("T984_C_SUB|aoe3|%d" % r.size())
	_cleanup_crown(crown, prev)
	if out_path != "":
		var dir := out_path.get_base_dir()
		if dir != "":
			DirAccess.make_dir_recursive_absolute(dir)
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		if fh != null:
			fh.store_string(JSON.stringify({"group": "C", "suites": suites, "seed": seed_num, "preflight": pf, "pre_merge_missing": pf.get("missing", []), "rows": rows}, " "))
			fh.close()
	print("T984_C_DONE|seed=%d|rows=%d" % [seed_num, rows.size()])
	get_tree().quit.call_deferred(0)
