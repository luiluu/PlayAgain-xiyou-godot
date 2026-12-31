extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## T1020：减益挂不上高层首领。三种用法（都不改数据，只量）：
## --mode=luck  每层守层者和我方四人的幸运、两个方向的几率倍数、首领自带的抗性免疫
## --mode=scan  启封角色招、敌人招里往对面挂状态／能力下降的效果逐条列出（几率、命中类型、对面是谁）
## --mode=cast  --skills=号:角色,…：把这一招真打在 --floors 各层守层者身上，记挂上了什么、几回合；必中，附加骰子压在 0.999999（必定的才挂得上）和 0 各一次
## 用法：godot --headless --audio-driver Dummy --path <工程> -s res://tests/test_main_loop.gd res://tests/virtual_player/t1020_debuff_probe.tscn -- --mode=luck --out=<json>

const TEAM := [100, 119, 25, 127]

var mode := "luck"
var pairs: Array = []


class CastLogic extends VPLogic:
	var roll := -1.0
	func item_hit(u: XBattler, skill: Dictionary, t: XBattler) -> float:
		return 1.0 if roll >= 0.0 else super(u, skill, t)
	func item_eva(u: XBattler, skill: Dictionary, t: XBattler) -> float:
		return 0.0 if roll >= 0.0 else super(u, skill, t)
	func _float(reason: String) -> float:
		var v: float = super(reason)
		return roll if roll >= 0.0 and reason in ["add_state", "add_debuff"] else v


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t1020_debuff_probe"):
		return
	floors = [1, 5, 10, 20, 28, 31, 33]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
		elif a.begins_with("--mode="):
			mode = a.substr(7)
		elif a.begins_with("--floors="):
			floors = Array(a.substr(9).split(",")).map(func(x): return int(x))
		elif a.begins_with("--skills="):
			pairs = Array(a.substr(9).split(",")).map(func(x): return [int(x.get_slice(":", 0)), int(x.get_slice(":", 1))])
	_run.call_deferred()


func _begin(f: int, team: Array, logic: XBattleLogic) -> XState:
	var sd := 20261231 + f * 100
	var lv := clampi(5 + f * 2, 10, 75)
	var built := _build_state("B", "jiusi", {"field": team, "roles": ["输出", "坦克", "辅助", "辅助"], "helper": 71}, f, lv, "war", sd)
	XState._become_current(built.state)
	seed(sd)
	logic.setup(int(GUARDIAN[f]) if GUARDIAN.has(f) else int(XGuardianRework.TROOPS[f]), built.state, XBattleRandom.create(str(built.state.random_master)))
	logic.auto = true
	return built.state


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1020_probe_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t1020_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	_reset_crown_file(tmp_crown)
	var out = {"luck": _luck, "scan": _scan, "cast": _cast}[mode].call()
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify(out, " "))
		fh.close()
	print("T1020_DONE " + mode)
	get_tree().quit.call_deferred(0)


func _luck() -> Array:
	var rows := []
	for f in floors:
		var lg := CastLogic.new()
		_begin(f, TEAM.duplicate(), lg)
		for e in lg.enemies:
			var a: XActor = lg.actors[0]
			var resist := []
			for t in e.all_traits():
				if int(t.code) in [12, 13, 14]:
					resist.append([int(t.code), int(t.dataId), float(t.value)])
			rows.append({"floor": f, "enemy": e.enemy_id, "name": e.display_name(), "boss": XTianqiCombat.is_boss(e), "hidden": e.hidden, "e_luk": roundi(e.luk),
				"luks": lg.actors.map(func(x): return roundi(x.luk)), "ours": lg._luk_rate(a, e), "theirs": lg._luk_rate(e, a), "resist": resist})
			print("T1020 ", JSON.stringify(rows[-1]))
	return rows


func _effects(r: Dictionary) -> Array:
	var out := []
	for e in r.get("effects", []):
		if int(e.code) == 21 or int(e.code) == 32:
			var id := int(e.dataId)
			var st: Dictionary = XDB.rec("States", id) if int(e.code) == 21 and id > 0 else {}
			out.append({"code": int(e.code), "id": id, "v1": float(e.value1), "name": str(st.get("name", "")), "harmful": id > 0 and int(e.code) == 21 and XSmartAI.harmful_state(id),
				"control": id > 0 and int(e.code) == 21 and XEnemy.boss_control_state(id), "kind": XBossStatus.kind_of(st) if not st.is_empty() else ""})
	return out


func _scan() -> Dictionary:
	var lg := CastLogic.new()
	_begin(28, TEAM.duplicate(), lg)
	var out := {"actor": [], "enemy": []}
	for id in XTianqiSkills._skills:
		var r := XDB.rec("Skills", int(id))
		var ef := _effects(r)
		if ef.is_empty() or not int(r.get("scope", 0)) in [1, 2, 3, 4, 5, 6]:
			continue
		var sp: Dictionary = XTianqiSkills.spec(int(id))
		out.actor.append({"id": int(id), "actor": int(sp.get("actor", 0)), "name": str(r.name), "hit": int(r.hitType), "scope": int(r.scope), "effects": ef, "desc": sp.get("desc", []),
			"t783": XTianqiSkills.data().tune.T783.skills.get(str(id), {}).has("hit_type")})
	var seen := {}
	for e in XDB.table("Enemies"):
		if not e is Dictionary or e.is_empty():
			continue
		for act in e.get("actions", []):
			seen[int(act.skillId)] = int(seen.get(int(act.skillId), 0)) + 1
	for id in seen:
		var r2 := XDB.rec("Skills", int(id))
		if r2.is_empty():
			continue
		var ef2 := _effects(r2)
		if not ef2.is_empty() and int(r2.get("scope", 0)) in [1, 2, 3, 4, 5, 6]:
			out.enemy.append({"id": int(id), "name": str(r2.name), "hit": int(r2.hitType), "users": seen[id], "effects": ef2})
	return out


func _cast() -> Array:
	var rows := []
	for p in pairs:
		var team := [p[1]] + [13, 96, 12].filter(func(x): return x != p[1])
		while team.size() < 4:
			team.append(100)
		for f in floors:
			for roll in [0.999999, 0.0]:
				var lg := CastLogic.new()
				_begin(f, team.duplicate(), lg)
				var u: XActor = lg.actors[0]
				var foes := lg.enemies.filter(func(e): return e.is_alive() and not e.hidden)
				var bosses := foes.filter(func(e): return XTianqiCombat.is_boss(e))
				var t: XEnemy = (bosses if not bosses.is_empty() else foes)[0]
				t.hp = t.mhp
				u.mp = u.mmp
				u.tp = u.max_tp()
				var before: Array = t.state_ids.duplicate()
				var b0: Array = Array(t.buffs).duplicate()
				lg.start_turn()
				lg.take_turn_start_logs()
				lg.roll = roll
				lg.act(u, XDB.rec("Skills", p[0]), t)
				lg.roll = -1.0
				var got := []
				for sid in t.state_ids:
					if not before.has(sid):
						got.append([int(sid), str(XDB.rec("States", int(sid)).name), int(t.state_turns.get(sid, -1))])
				var bd := []
				for i in 8:
					if t.buffs[i] != b0[i]:
						bd.append([i, t.buffs[i], t.buff_turns[i]])
				rows.append({"skill": p[0], "actor": p[1], "floor": f, "roll": roll, "boss": t.enemy_id, "alive": t.is_alive(), "states": got, "buffs": bd})
				print("T1020 ", JSON.stringify(rows[-1]))
	return rows
