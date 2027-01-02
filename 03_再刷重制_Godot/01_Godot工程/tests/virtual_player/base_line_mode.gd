extends RefCounted
## 【cc·T879】量基准模式（敌人统一线设计稿 2.2、5.1）：基准队对标准靶一回合打多少直伤，出 H、G、E、A、S、L 和参考队逐人值。
## 只由 baseline_dps.gd 的 --base 调用；不给 --base 这里一行都不跑，原来的量法不变。只量、不改任何数据。
##   … res://tests/virtual_player/baseline_dps.tscn -- --base --floors=22 --difficulty=jianxian --seed=1 --out=<json> [--foes=1-5] [--turns=N]
##
## 标准靶：n 只同一种普通敌人（只会普攻、无闪避、无回血、无被动、元素 1 倍，承伤只带游戏给全部敌人的仓库倍率，写进 freeze.foe_take），生命钉到不会被一下打穿，攻压到 1，双防按本队主攻 A 和本层目标通过率 r(f) 钉。
##   开打前逐项断言，靶子本身不合格就报错。我方开场状态带来的元素倍率或负回血率照常生效，并记在 opening。
## 每回合两边生命补满；每次行动前靶子再补满。单体招一律打 1 号靶。目标回合数＝本档回合数（--turns 可改）。
## 只计直伤：每次行动前后靶子掉的血；回合开始／回合末的持续伤害单列 dot，不算进 H；读靶子生命的那部分，同一随机种子换一倍血再打一遍，
##   两遍一样的算直伤，不一样的按「常数＋比例×血」拆，只留常数。两遍分叉时让双倍血侧复放单倍血侧的行动，仍对不上就标 split_ok=false。
## 建档：默认走进度标尺正式建档器（ladder_build.gd），freeze.kit 写它的版本号；--snapshots=<目录>（floor_<层>*.json）改喂存档，freeze.kit 写 snapshot。

const RF := preload("res://tests/virtual_player/real_floor.gd")
const TB := preload("res://tests/virtual_player/team_builder.gd")
const LB := preload("res://tests/virtual_player/ladder_build.gd")
const VERSION := "base-1"
const LADDER := "v0.2"   # 进度标尺版本（人数、沉淀照它 4.1）
const POOL_HP := 1.0e9

var bd                    # baseline_dps 节点（借 level_cap、fabao_cap、_snapshot_bases）
var foes: Array = [1, 2, 3, 4, 5]
var turns := 0            # 0＝照本档目标回合
var runeword_mode := "ladder"   # T608：ladder（现行默认）／off（全不穿）／full（按解锁档全穿）
var errors: Array = []


func run(node, floors: Array, difficulty: String, seed_val: int) -> Dictionary:
	bd = node
	LB.runeword_mode = runeword_mode
	var rows := []
	var snap: bool = str(bd.snapshots) != ""
	for f in floors:
		var states := []
		if snap:
			for st in bd._snapshot_bases(f):
				states.append(st)
		else:
			states.append(_ladder_state(f, difficulty, seed_val))
		for i in states.size():
			if states[i] == null:
				continue
			var row := measure(states[i], f, difficulty, seed_val)
			row["team_idx"] = i
			rows.append(row)
			print("BASE floor=%d diff=%s seed=%d H=%.0f G=%s E=%.0f A=%s ok=%s" % [f, difficulty, seed_val, float(row.H), JSON.stringify(row.G), float(row.E), JSON.stringify(row.A), row.split_ok])
	return {"freeze": freeze("snapshot" if snap else LB.KIT), "rows": rows, "errors": errors}


# ---------------- 建档 ----------------

func _ladder_state(f: int, difficulty: String, seed_val: int) -> XState:
	var p := LB.pick_team(difficulty, seed_val)
	if p.is_empty():
		errors.append("no_team:%s:%d" % [difficulty, seed_val])
		return null
	var b := LB.build(f, difficulty, difficulty, p.team, p.helper, seed_val)
	if not b.report.missing.is_empty():
		errors.append("missing:%d:%s" % [f, ",".join(b.report.missing)])
	return b.state


# ---------------- 一格 ----------------

func measure(s: XState, f: int, difficulty: String, seed_val: int) -> Dictionary:
	XState._become_current(s)
	# 35 层借 33 层的图。换当前档清掉临时层号，读队伍参照时会按 33 层清掉 35 层天平货。
	if f == 35 and int(s.flags.get(RF.KEY, 0)) == f and int(s.map_id) == RF.map_of(f):
		RF.summit_enter(f)
	var members := s.battle_members().slice(0, 4)
	for a in members:
		a.recover_all()
	var ref := party_ref(members, s)
	var row := {"floor": f, "diff": difficulty, "seed": seed_val, "E": ref.E, "A": ref.A, "S": ref.S, "L": ref.L, "team": ref.team, "a_fill": ref.a_fill,
		"helper": int(s.battle_slots[XTianqi.HELPER_SLOT]) if XTianqiCombat.has_helper(s) else 0, "r": XTianqiEnemyLine.r_floor(f), "split_ok": true, "per_foes": {}, "G": {}}
	var df := XTianqiEnemyLine.defense(f, row.r)  # T889：靶子抗性按本层基准定，不看队伍的攻击
	var mdf := XTianqiEnemyLine.defense(f, row.r)
	row["target"] = {"def": df, "mdf": mdf}
	var n_turns: int = turns if turns > 0 else int(bd.TARGET_TURNS[difficulty])
	row["turns"] = n_turns
	var dump := s.to_dict().duplicate(true)
	var errors_before := errors.size()
	var replays := {}
	# 先跑完所有原始配对，回放不挪动其余只数的首轮。
	for n in foes:
		var a := _fight(_copy(dump, s), n, n_turns, seed_val, POOL_HP, df, mdf)
		var b := _fight(_copy(dump, s), n, n_turns, seed_val, POOL_HP * 2.0, df, mdf)
		var r := split(a, b, n_turns)
		row.per_foes[str(n)] = r
		if not r.ok:
			var first := _action_split(a.actions, b.actions)
			if not first.is_empty():
				replays[n] = {"one": a, "first": first}
	if errors.size() == errors_before:
		for n in replays:
			var entry: Dictionary = replays[n]
			var b := _fight(_copy(dump, s), n, n_turns, seed_val, POOL_HP * 2.0, df, mdf, entry.one.actions)
			var r := split(entry.one, b, n_turns)
			r["replay"] = true
			r["first_action_split"] = entry.first
			if not b.replay_error.is_empty():
				r["replay_error"] = b.replay_error
				r.ok = false
			row.per_foes[str(n)] = r
	row.split_ok = row.per_foes.values().all(func(r): return r.ok)
	var h := float(row.per_foes.get("1", {}).get("direct", 0.0))
	row["H"] = roundi(h)
	row.merge(RF.row())
	for n in foes:
		if n > 1 and h > 0.0:
			row.G[str(n)] = roundi(float(row.per_foes[str(n)].direct) / h * 100.0)
	return row


static func _action_split(a: Array, b: Array) -> Array:
	for i in maxi(a.size(), b.size()):
		var one: Array = a[i] if i < a.size() else []
		var two: Array = b[i] if i < b.size() else []
		if one != two:
			return [one, two]
	return []


## 上场 4 人的 E、A、S、L 和逐人参照；A 只看输出位，按本人主招实际读的属性归物理／魔法侧，缺一侧就借另一侧并记 a_fill
static func party_ref(members: Array, s: XState) -> Dictionary:
	var team := []
	var phys := []
	var mag := []
	for a in members:
		var id := int(a.actor_id)
		var tk := float(XTianqiCombat.taken_parts(a, s).get("mult", 1.0))
		var tp: float = a.sparam(6)
		var tm: float = a.sparam(7)
		var w: Dictionary = LB.K.main_weights(a)
		var is_phys := float(w.get("atk", 0.0)) >= float(w.get("mat", 0.0))
		var out: bool = TB.role_of(id) == "输出"
		if out:
			(phys if is_phys else mag).append(float(a.param(2 if is_phys else 4)))
		team.append({"id": id, "out": out, "phys": is_phys, "weak": XTianqiSkills.is_weak(id, true), "mhp": int(a.mhp), "atk": roundi(a.param(2)), "def": roundi(a.param(3)), "mat": roundi(a.param(4)),
			"mdf": roundi(a.param(5)), "agi": roundi(a.param(6)), "luk": roundi(a.param(7)), "take_phys": roundi(tk * tp * 100.0), "take_mag": roundi(tk * tm * 100.0),
			"take_certain": roundi(tk * minf(1.0, maxf(tp, tm)) * 100.0), "hit": 100, "eva": roundi(a.xparam(1) * 100.0), "mev": roundi(a.xparam(4) * 100.0)})
	var fill := "" if not phys.is_empty() and not mag.is_empty() else "atk" if phys.is_empty() and not mag.is_empty() else "mat" if mag.is_empty() and not phys.is_empty() else "both"
	return {"team": team, "E": team.reduce(func(t, m): return t + int(m.mhp), 0), "a_fill": fill,
		"A": {"atk": roundi(median(phys if not phys.is_empty() else mag)), "mat": roundi(median(mag if not mag.is_empty() else phys))},
		"S": roundi(median(team.map(func(m): return m.agi))), "L": roundi(median(team.map(func(m): return m.luk)))}


static func median(v: Array) -> float:
	if v.is_empty():
		return 0.0
	var a := v.duplicate()
	a.sort()
	return (float(a[(a.size() - 1) / 2]) + float(a[a.size() / 2])) / 2.0


static func _copy(d: Dictionary, src: XState) -> XState:
	var c := XState.from_dict(d.duplicate(true))
	RF.carry(src, c)
	return c


## 两遍（血 P、2P）逐条对：一样的是直伤；不一样的按 常数＋k×血 拆，留常数（负的按 0）。行动顺序对不上就不拆，标 ok=false
static func split(a: Dictionary, b: Dictionary, n_turns: int) -> Dictionary:
	var direct := 0.0
	var read_hp := 0.0
	var per := []
	per.resize(n_turns)
	per.fill(0.0)
	var ok: bool = a.rows.size() == b.rows.size()
	var skills := {}
	var diverge := []   # 第一处对不上：[a 的那条, b 的那条]，查原因用
	for i in a.rows.size():
		var x: Array = a.rows[i]   # [回合, 角色, 招, 第几只靶, 掉血]
		var d := float(x[4])
		if diverge.is_empty() and (i >= b.rows.size() or x.slice(0, 4) != b.rows[i].slice(0, 4)):
			diverge = [x, b.rows[i] if i < b.rows.size() else []]
		if ok:
			var y: Array = b.rows[i]
			if x.slice(0, 4) != y.slice(0, 4):
				ok = false
			elif d != float(y[4]):
				var c := maxf(0.0, 2.0 * d - float(y[4]))
				read_hp += d - c
				d = c
				skills[str(x[2])] = true
		direct += d
		per[int(x[0])] += d
	var result := {"direct": direct / float(n_turns), "per_turn": per, "read_hp": read_hp / float(n_turns), "read_hp_skills": skills.keys(), "dot": float(a.dot) / float(n_turns), "kills": [a.get("kills", 0), b.get("kills", 0)], "dot2": float(b.dot) / float(n_turns), "ok": ok, "diverge": diverge, "n_rows": [a.rows.size(), b.rows.size()]}
	var opening: Array = [a.get("opening", {}), b.get("opening", {})]
	if not opening[0].is_empty() or not opening[1].is_empty():
		result["opening"] = opening
	return result


# ---------------- 标准靶 ----------------

static var _dummy := 0

## 第一只合格的普通敌人：只会普攻、备注和被动为空、不是首领／守层者
static func dummy_enemy() -> int:
	if _dummy > 0:
		return _dummy
	for r in XDB.table("Enemies"):
		if not r is Dictionary:
			continue
		var id := int(r.get("id", 0))
		if id <= 0 or XGuardianRework.floor_of(id) > 0 or XEnemy.boss_id(id) or str(r.get("name", "")) == "":
			continue
		var acts: Array = r.get("actions", [])
		if acts.is_empty() or not acts.all(func(x): return int(x.skillId) == 1):
			continue
		if str(r.get("note", "")).contains("assive") or not (r.get("traits", []) as Array).all(func(t): return int(t.code) == 22 and int(t.dataId) == 0 or int(t.code) == 31 or int(t.code) == 22 and float(t.value) == 0.0):
			continue
		_dummy = id
		return id
	return 0


static func _pin(e, i: int, want: float) -> void:
	for _n in 8:
		e.param_mark_dirty()
		e.param_refresh()
		var cur := float(e.param(i))
		if absf(cur - want) < 1.0:
			break
		var raw := float(e.param_base_unscaled(i)) + float(e.added_params.get(i, 0.0))
		var k := cur / raw if raw > 0.0 and cur > 0.0 else 1.0
		e.add_param(i, (want - cur) / maxf(1e-6, k))
	e.param_mark_dirty()
	e.param_refresh()


static func check_dummy(e: XEnemy, hp: float, df: int, mdf: int, opening: Dictionary) -> Array:
	var bad := []
	if absf(float(e.mhp) - hp) > hp * 1e-6:
		bad.append("mhp=%s" % e.mhp)
	for i in [2, 4]:   # 靶子的攻击只要小到打不疼人；难度倍率会把 1 取整成 4，不算错
		if float(e.param(i)) > 10.0:
			bad.append("param%d=%s want <=10" % [i, e.param(i)])
	for p in [[3, df], [5, mdf]]:
		if absf(float(e.param(p[0])) - float(p[1])) > 1.0:
			bad.append("param%d=%s want %s" % [p[0], e.param(p[0]), p[1]])
	for i in [1, 4, 5, 6, 7]:   # 闪避、魔闪、魔反、反击、回血
		var value := e.xparam(i)
		if absf(value) <= 1e-9:
			continue
		# xparam 7 走状态特性的加和，再乘仓库倍率。要由我方挂的状态解释全部差值。
		if i == 7 and value < 0.0 and absf(value - _our_opening_hrg(e)) <= 1e-9:
			opening["xparam7"] = value
		else:
			bad.append("xparam%d=%s" % [i, value])
	for i in [6, 7]:   # 物理／魔法承伤率：靶子带不带仓库倍率照游戏一样带着，H 才对得上真怪掉血；除此以外不许有别的
		if absf(float(e.sparam(i)) - e.warehouse_rate()) > 1e-9:
			bad.append("sparam%d=%s" % [i, e.sparam(i)])
	var deck := XTianqiElements.deck_on(XState.current)
	for el in range(1, 16):
		var rate := e.element_rate(el)
		var base := XTianqiElements.static_enemy_rate(e, el, XState.current) if deck else rate
		if absf(base - 1.0) > 1e-9:
			bad.append("element%d_base=%s" % [el, base])
			continue
		if absf(rate - 1.0) <= 1e-9:
			continue
		if absf(rate - XTianqiElements.with_foe_states(e, el, base)) <= 1e-9:
			opening["element%d" % el] = rate
		else:
			bad.append("element%d=%s" % [el, rate])
	if not opening.is_empty():
		opening["states"] = e.state_ids.filter(func(id): return e.foe_states_ours.has(id))
	if XTianqiElements.is_boss_enemy(e) or XGuardianRework._floor(e) > 0:
		bad.append("boss_or_floor")
	return bad


static func _our_opening_hrg(e: XEnemy) -> float:
	var value := 0.0
	for st in e.states() + e.floor_states():
		if not e.foe_states_ours.has(int(st.get("id", 0))):
			continue
		for tr in st.get("traits", []):
			if int(tr.code) == XBattler.TRAIT_XPARAM and int(tr.dataId) == 7:
				value += float(tr.value)
	return value * e.warehouse_rate()


static func _decision(logic: XBattleLogic, u: XBattler, cmd: Array, turn_no: int, slot: int) -> Array:
	var skill: Dictionary = cmd[0] if cmd[0] is Dictionary else {}
	return [turn_no, slot, logic.stable_id(u), int(skill.get("id", 0)), XBattleLogic.is_item(skill),
		logic.stable_id(cmd[1]) if cmd[1] is XBattler else ""]


## 回放只取技能号和目标身份。技能数据、能否施放、命中和伤害由双倍血侧当场结算。
static func _replay_command(logic: XBattleLogic, u: XBattler, saved: Array) -> Array:
	if int(saved[3]) == 0:
		return [null, null]
	var skill := XDB.rec("Items" if saved[4] else "Skills", int(saved[3]))
	if not logic.can_move(u) or not logic.can_use(u, skill):
		return []
	var chosen: XBattler = null
	if saved[5] != "":
		for b in logic.actors + logic.enemies:
			if logic.stable_id(b) == saved[5]:
				chosen = b
				break
		if chosen == null or chosen.is_dead() != (int(skill.get("scope", 0)) in [9, 10]):
			return []
	return [skill, chosen]


func _fight(s: XState, n: int, n_turns: int, seed_val: int, hp: float, df: int, mdf: int, replay: Array = []) -> Dictionary:
	XState._become_current(s)
	for a in s.battle_members():
		a.recover_all()
	seed(seed_val)
	var eid := dummy_enemy()
	if eid <= 0:
		errors.append("no_dummy")
		return {"rows": [], "dot": 0.0}
	# 借一个敌群号，内存里把成员换成 n 只标准靶、去掉事件页，开完就还原
	var tid := LB.K._troop(null)
	var tr: Dictionary = XDB.table("Troops")[tid]
	var keep := [tr.members, tr.pages]
	var ms := []
	for i in n:
		ms.append({"enemyId": eid, "x": 200 + i * 90, "y": 300, "hidden": false})
	tr.members = ms
	tr.pages = []
	var logic := XBattleLogic.new()
	RF.open_dummy(logic, tid, s, XBattleRandom.create(XRandomStream.hex64(seed_val * 1009 + n)))
	logic.auto = true
	var foe: Array = logic.enemies
	for e in foe:
		_pin(e, 0, hp)
		_pin(e, 2, 1.0)
		_pin(e, 4, 1.0)
		_pin(e, 3, df)
		_pin(e, 5, mdf)
		e.hp = e.mhp
	var bad := [] if foe.size() == n else ["foes=%d" % foe.size()]
	var opening := {}
	for i in foe.size():
		var effects := {}
		bad.append_array(check_dummy(foe[i], hp, df, mdf, effects))
		if not effects.is_empty():
			opening[str(i + 1)] = effects
	if not bad.is_empty():
		errors.append("dummy:%d:%s" % [n, ",".join(bad)])
	var rows := []
	var actions := []
	var replay_error := []  # [原因, 回合, 第几手, 单倍血动作, 双倍血动作]。1 次序，2 不能施放，3 没执行，4 手数。
	var dot := 0.0
	var kills := 0   # 靶子被按生命百分比的伤害、斩杀打死几次；当场复活（状态、强化照留），不让后面几回合没靶可打
	for t in n_turns:
		for a in logic.actors:
			if a.hp <= 0:
				a.remove_state(1)
				if not logic.next_order.has(a):
					logic.next_order.append(a)
			a.hp = a.mhp
		_fill(foe)
		var snap: Dictionary = bd._enemy_snap(logic)
		logic.start_turn()
		logic.take_turn_start_logs()
		dot += _lost(foe)
		kills += _revive(logic, foe, snap)
		var guard := 0
		while guard < 120:
			var u := logic.next_subject()
			if u == null or logic.is_over():
				break
			guard += 1
			_fill(foe)
			var cleared := logic.take_cleared(u)
			var cmd := [null, null] if cleared else logic.decide(u)
			if u is XActor and cmd[0] is Dictionary and int(cmd[0].get("scope", 0)) == 1:
				cmd[1] = foe[0]
			var actual := _decision(logic, u, cmd, t + 1, guard)
			var saved: Array = replay[actions.size()] if actions.size() < replay.size() else []
			var replaced := false
			if not replay.is_empty():
				if saved.is_empty() or saved.slice(0, 3) != actual.slice(0, 3):
					replay_error = [1, t + 1, guard, saved, actual]
					break
				if saved != actual:
					replaced = true
					cmd = [] if cleared and int(saved[3]) > 0 else _replay_command(logic, u, saved)
					if cmd.is_empty():
						replay_error = [2, t + 1, guard, saved, actual]
						break
			actions.append(saved if replaced else actual)
			var pre: Array = foe.map(func(e): return float(e.hp))
			snap = bd._enemy_snap(logic)
			var logs := logic.act(u, cmd[0], cmd[1])
			if replaced and int(saved[3]) > 0 and not logs.any(func(e):
					return e is Dictionary and is_same(e.get("user"), u) and ((e.get("type") == "guard" and int(saved[3]) == XBattleLogic.GUARD_SKILL) or
					(e.get("type") == "action" and int(e.get("skill", {}).get("id", 0)) == int(saved[3])))):
				replay_error = [3, t + 1, guard, saved, actual]
				break
			for i in foe.size():
				var d := float(pre[i]) - float(foe[i].hp)
				if d > 0.0:
					rows.append([t, int(u.actor_id) if u is XActor else -1, int(cmd[0].get("id", 0)) if cmd[0] is Dictionary else 0, i, d])
			kills += _revive(logic, foe, snap)
		if not replay_error.is_empty():
			break
		if logic.is_over():
			errors.append("over:n%d:t%d" % [n, t])
			break
		_fill(foe)
		snap = bd._enemy_snap(logic)
		logic.end_turn()
		dot += _lost(foe)
		kills += _revive(logic, foe, snap)
	logic.end_battle(0)
	tr.members = keep[0]
	tr.pages = keep[1]
	if replay_error.is_empty() and not replay.is_empty() and actions.size() != replay.size():
		replay_error = [4, actions.size(), replay.size()]
	return {"rows": rows, "dot": dot, "kills": kills, "opening": opening, "actions": actions, "replay_error": replay_error}


func _revive(logic, foe: Array, snap: Dictionary) -> int:
	var n := foe.filter(func(e): return e.is_dead()).size()
	if n > 0:
		bd._revive_enemies(logic, snap)
	return n


static func _fill(foe: Array) -> void:
	for e in foe:
		if e.is_alive():
			e.hp = e.mhp
			e.immortal = true   # 靶子不倒：按生命百分比的持续伤害一回合能打掉九成多，两遍一边倒一边没倒，后面的出手就分叉了。行动序列收尾会清掉，所以每次补满都重挂


static func _lost(foe: Array) -> float:
	return foe.reduce(func(t, e): return t + float(e.mhp) - float(e.hp), 0.0)


# ---------------- 冻结点 ----------------

## 普通敌人身上实际的承伤倍率。现场建一只来读，不抄倍率表：T996 拆掉仓库倍率以后这里自己变 1
static func foe_take() -> float:
	if XState.current == null:   # 一场都没建成（如抽不出队）：别在这里崩，盖掉真正的报错
		return 0.0
	return float(XEnemy.new().setup(dummy_enemy(), XState.current.difficulty, 100.0).sparam(6))


## 换了任何一项就算新一批，不和旧批混（设计稿 2.2 末条）
func freeze(kit: String) -> Dictionary:
	var code := HashingContext.new()
	code.start(HashingContext.HASH_MD5)
	var data := HashingContext.new()
	data.start(HashingContext.HASH_MD5)
	var off := {}
	var re := RegEx.create_from_string("(?m)^static var ([A-Z][A-Z0-9_]*)\\s*:?=\\s*(true|false)\\b")
	for p in _files("res://modes/xiyou", ".gd") + ["res://tests/virtual_player/base_line_mode.gd", "res://tests/virtual_player/ladder_build.gd", "res://tests/virtual_player/t438_d271_benchmark.gd", "res://tests/virtual_player/team_builder.gd", "res://tests/virtual_player/k_calibrate.gd"]:
		var txt := FileAccess.get_file_as_string(p)
		code.update((p + txt).to_utf8_buffer())
		var found := re.search_all(txt)
		if found.is_empty():
			continue
		var sc = load(p)
		for m in found:
			var v = sc.get(m.get_string(1))
			if v is bool and v != (m.get_string(2) == "true"):
				off["%s.%s" % [p.get_file().get_basename(), m.get_string(1)]] = v
	for p in _files("res://modes/xiyou/tianqi_data", ".json"):
		data.update((p + FileAccess.get_file_as_string(p)).to_utf8_buffer())
	var out := {"tool": VERSION, "K": XTianqiCombat.combat_rule("base_damage"), "enemy_hp_pct": XTianqiCombat.combat_rule("enemy_hp_pct"), "ladder": LADDER, "kit": kit, "foe_take": foe_take(),
		"code_md5": code.finish().hex_encode(), "data_md5": data.finish().hex_encode(), "switches_off_default": off, "rules": XTianqi.RULES_VERSION, "pool_hp": POOL_HP, "goods": "on" if RF.goods else "off"}
	if runeword_mode != "ladder":
		out["runeword_mode"] = runeword_mode
	return out


static func _files(dir: String, ext: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(ext):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir.path_join(d), ext))
	out.sort()
	return out
