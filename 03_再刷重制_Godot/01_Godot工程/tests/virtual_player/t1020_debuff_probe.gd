extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## T1020：减益挂不上高层首领。三种用法（都不改数据，只量）：
## --mode=luck  每层守层者和我方四人的幸运、两个方向的几率倍数、首领自带的抗性免疫
## --mode=scan  启封角色招、敌人招里往对面挂状态／能力下降的效果逐条列出（几率、命中类型、对面是谁）
## --mode=cast  --skills=号:角色,…：把这一招真打在 --floors 各层守层者身上，记挂上了什么、几回合；必中，附加骰子压在 0.999999（必定的才挂得上）和 0 各一次
## --mode=audit --pairs=<json>：[[招号,角色号],…]，每人在 --floors 各开一场，同一只首领上逐招打：改前（骰子 0）、改后（骰子两头），记结算当下挂没挂上、行动收尾后还剩几回合
## 用法：godot --headless --audio-driver Dummy --path <工程> -s res://tests/test_main_loop.gd res://tests/virtual_player/t1020_debuff_probe.tscn -- --mode=luck --out=<json>

const TEAM := [100, 119, 25, 127]

var mode := "luck"
var pairs: Array = []


## audit 盯首领用：每一次 add_state／remove_state 真改了什么、是谁调的，都记一条（新增／刷新／没挂上／清除）
class WatchEnemy extends XEnemy:
	var log: Array = []

	func add_state(id: int, random: XRandomStream = null) -> void:
		if id == 1:  # 台子保活：要看的是整招打完挂了什么，打倒了就看不到后面几段
			hp = mhp
			log.append({"op": "保活", "key": "1", "by": caller()})
			return
		var had: Array = state_ids.duplicate()
		var turns: int = int(state_turns.get(id, 0))
		super(id, random)
		var fresh := state_ids.filter(func(x): return not had.has(x))
		var op := "新增" if fresh.has(id) else ("换成" if not fresh.is_empty() else ("刷新" if had.has(id) and state_ids.has(id) else "没挂上"))
		log.append({"op": op, "key": str(id), "to": fresh, "turns": int(state_turns.get(id if fresh.is_empty() or fresh.has(id) else fresh[0], 0)), "was": turns, "by": caller()})

	func remove_state(id: int) -> void:
		var had: bool = state_ids.has(id)
		super(id)
		if had and not state_ids.has(id):
			log.append({"op": "清除", "key": str(id), "by": caller()})

	## 调用栈里第一个不是「转手」的函数
	static func caller() -> String:
		for fr in get_stack():
			var file := str(fr.source).get_file()
			if file.begins_with("t1020_") or file in ["battler.gd", "enemy.gd", "resource_context.gd"] or str(fr.function) in ["_state_add", "_state_remove", "sequence_buff", "add_debuff_effect"]:
				continue
			return "%s:%s" % [file, fr.function]
		return "?"


class CastLogic extends VPLogic:
	var roll := -1.0
	var tried := {}  # audit：{效果: [每一次尝试的结果]}，多段各记各的
	var foe: XBattler = null

	func _apply_effect(u: XBattler, t: XBattler, eff: Dictionary, r: Dictionary) -> void:
		if t != foe or not (t is WatchEnemy) or not int(eff.code) in [21, 32]:
			super(u, t, eff, r)
			return
		var code := int(eff.code)
		var ids: Array = [int(eff.dataId)] if code == 32 or int(eff.dataId) > 0 else u.attack_states()  # 0＝武器、被动的普攻附着，每个都算一次尝试
		var why := {}
		for id in ids:
			why[id] = _why(u, t, code, int(id))
		var alive: bool = t.is_alive()
		var from: int = t.log.size()
		super(u, t, eff, r)
		for id in ids:
			var key := ("b%d" if code == 32 else "%d") % int(id)
			var hits: Array = t.log.slice(from).filter(func(x): return x.key == key and x.op != "清除")
			tried.get_or_add(key, []).append("倒下" if not alive else (hits[0].op + (str(hits[0].to[0]) if hits[0].op == "换成" else "") if not hits.is_empty() else why[id]))

	## 这一次没挂上的话是谁拦的（先看免疫，再看有效度，都没有就是骰子没过）
	func _why(_u: XBattler, t: XBattler, code: int, id: int) -> String:
		if code == 32:
			return "拦:有效度0" if t.debuff_rate(id) <= 0.0 else "拦:几率"
		if t.traits_set(XBattler.TRAIT_STATE_RESIST).has(id):
			return "拦:免疫"
		return "拦:有效度0" if state_rate(t, id) <= 0.0 else "拦:几率"

	func sequence_buff(t: XBattler, pid: int, add: bool, buff: bool, turns: int, alien_routed := false) -> void:
		var v0: int = t.buffs[pid]
		var n0: int = t.buff_turns[pid]
		super(t, pid, add, buff, turns, alien_routed)
		if t is WatchEnemy and not buff:
			var v: int = t.buffs[pid]
			var op := ("新增" if v < v0 else ("刷新" if v < 0 else "没挂上")) if add else ("清除" if v0 < 0 and v >= 0 else "")
			if op != "":
				t.log.append({"op": op, "key": "b%d" % pid, "to": [], "turns": t.buff_turns[pid], "was": n0, "by": WatchEnemy.caller()})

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
		elif a.begins_with("--pairs="):
			pairs = JSON.parse_string(FileAccess.get_file_as_string(a.substr(8)))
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
	var out = {"luck": _luck, "scan": _scan, "cast": _cast, "audit": _audit}[mode].call()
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


func _audit() -> Array:
	var rows := []
	var by := {}
	for p in pairs:
		by.get_or_add(int(p[1]), []).append(int(p[0]))
	for f in floors:
		for aid in by:
			var team := [aid] + [13, 96, 12].filter(func(x): return x != aid)
			while team.size() < 4:
				team.append(100)
			var lg := CastLogic.new()
			_begin(f, team, lg)
			var u: XActor = lg.actors[0]
			var t: XEnemy = lg.enemies.filter(func(e): return not e.hidden and XTianqiCombat.is_boss(e))[0]
			_watch(t)
			lg.foe = t
			lg.start_turn()
			lg.take_turn_start_logs()
			var base: Array = t.state_ids.duplicate()
			for sid in by[aid]:
				var row := {"skill": sid, "actor": aid, "floor": f, "boss": t.enemy_id, "expect": []}
				for ef in _effects(XDB.rec("Skills", sid)):
					if ef.id > 0 or ef.code == 32:
						ef.immune = ef.code == 21 and (t.traits_set(XBattler.TRAIT_STATE_RESIST).has(ef.id) or lg.state_rate(t, ef.id) <= 0.0)
						ef.timing = int(XDB.rec("States", ef.id).get("autoRemovalTiming", 0)) if ef.code == 21 else 1
						if ef.code == 21 and ef.v1 < 1.0:
							ef.through = XTianqiElementEffects.old_state_through(lg, u, t, XDB.rec("Skills", sid), ef.id)  # 写明几率的旧状态另看该系抗性（T891）
						row.expect.append(ef)
				for luck in [false, true]:
					for roll in ([0.999999, 0.0] if luck else [0.0]):  # 改前只看最有利的骰子
						for m in lg.actors:
							if m.is_dead():
								m.remove_state(1)
							m.hp = m.mhp
							m.mp = m.mmp
							m.tp = m.max_tp()
						for x in t.state_ids.duplicate():
							if not base.has(x):
								t.remove_state(x)
						for i in 8:
							t.buffs[i] = 0
							t.buff_turns[i] = 0
						t.hp = t.mhp
						var war := _war_unit(lg, t)
						if not war.is_empty():
							war.fervor = 0  # 每一招都从 0 层战意打起，前一招攒的不算到这一招头上
						XTianqiCombat.DEBUFF_LUCK = luck
						lg.roll = roll
						lg.tried = {}
						t.log = []
						var had: Array = t.state_ids.duplicate()
						lg.act(u, XDB.rec("Skills", sid), t)
						lg.roll = -1.0
						var got := {}
						for x in t.state_ids:
							if not base.has(x):
								got[str(x)] = int(t.state_turns.get(x, -1))
						for i in 8:
							if t.buffs[i] < 0:
								got["b%d" % i] = t.buff_turns[i]
						row["%s_%s" % ["new" if luck else "old", "hi" if roll > 0.5 else "lo"]] = {"tried": lg.tried, "log": t.log.duplicate(), "got": got, "alive": t.is_alive(), "had": had, "fervor": int(war.get("fervor", -1))}
				rows.append(row)
			print("T1020_AUDIT %d %d" % [f, aid])
	XTianqiCombat.DEBUFF_LUCK = true
	return rows


## 原地换成记账的子类：别处拿着的引用不变
func _watch(t: XEnemy) -> void:
	var keep := {}
	for p in t.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			keep[p.name] = t.get(p.name)
	t.set_script(WatchEnemy)
	for k in keep:
		t.set(k, keep[k])


func _war_unit(lg: XBattleLogic, t: XEnemy) -> Dictionary:
	if not XTianqiWarAlien.active(lg):
		return {}
	var r: Dictionary = XTianqiWarAlien.fight(lg).units.get(t, {})
	return r if str(r.get("kind", "")) == "fervor" else {}
