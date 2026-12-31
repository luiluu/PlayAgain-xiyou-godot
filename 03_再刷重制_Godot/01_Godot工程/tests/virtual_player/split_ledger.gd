extends RefCounted
## 【cc·T1017 返修1】一场战斗的分账。只看不改：前后各拍一次血量和状态来比，不取随机数。`t438._fight_troop` 在 split_on 时建，结果进 r.split。
## 键一律英文和数字（云端收数会丢中文键）。敌人键＝"序号:敌人号"，角色键＝角色号，状态键＝状态号，能力下降＝"b能力号"。
##   foe／ours  掉血：n 行动里打的、i 即死（有明确来源的才算：挂死亡状态、单下 ≥1e12）、e 回合末、s 回合开始、o 别的（敌群事件直接改血、夹血；事件强制出的招算 n）；g 回上来的血；bal 应为 0（开场血−掉＋回−现在的血）
##              q 疑似即死：倒下那一下战报解释不到一半，又找不到来源。已经算在 n/e/s/o 里了，这里只是另记一份，调血时不许拿它去扣
##   kills      每个倒下只记一行 [回合, 行动序号, 来源, 招号, 倒下的人, 类别 n/i/e/s/o；疑似的写 q]
##   boss       每只敌人：can 本该行动几次（轮到的＋被控得排不进、被剔出的）、act 自己真出手几次、lost 被控没轮到几次、on {减益: 那几次里有几次在身上}、main 是不是首领（召唤出来的、陪打的写 false，统计首领时不算它们）、
##              forced 场上事件强制它放成了几次（另记，不进 can／act）、fail 强制了但没放成、took 其中顶掉它自己那一格的（那一格也不进 can）、fon 强制那几次出手前身上的减益。减益一律在出手前看
##              覆盖率＝on ÷ can，别拿 put 里的命中次数当覆盖
##              开战和新敌人一出现就登记（T1017 返修3）：首领一次没动就倒下也在，can 写 0
##   mob_only   这场从头到尾没有首领（纯杂兵）。写了真，汇总才拿全体敌人当首领那几栏；没写却找不到首领＝坏数
##   put        我方往敌人身上挂：add 新挂上、again 刷新、immune 挡掉（抗性、霸体、首领减半规则）、miss 没掷中（技能效果掷的；装备命中时挂的没掷中看不见）、gone 没到期就没了、out 到期、dead 随倒下没了
##   seal       每个角色，每回合各最多记一次：turns 开始时活着的回合、stuck 整回合没出手的、down 出手前倒下的、mute 出手时有招被封的、self 没出手的回合里自己放招付的控制（T1012 自晕）还在身上的、cut 没轮到就打完了的（最后一回合）
## 从简：直接写状态表、不经战斗逻辑 _state_add 的即死认不出来源，落在 q；要拆准得在战斗逻辑里打标。
## 从简：同一次行动里挂上又没了的减益看不见；要逐次看时在 _state_remove 也挂一笔。

const DEAD := 1
const INST := 1e12

static var log_on := OS.get_cmdline_user_args().has("--split-log")   # 逐笔打印，查账用

var L: XBattleLogic
var foe := {"q": 0.0, "n": 0.0, "i": 0.0, "e": 0.0, "s": 0.0, "o": 0.0, "g": 0.0}
var ours := {"q": 0.0, "n": 0.0, "i": 0.0, "e": 0.0, "s": 0.0, "o": 0.0, "g": 0.0}
var kills := []
var boss := {}
var put := {}
var seal := {}
var seq := 0
var _hp := {}       # 战斗者 → 上一拍的血
var _hp0 := {}      # 战斗者 → 头一次见到的血
var _on := {}       # 敌人 → {减益: 剩余回合}
var _left := {}     # 敌人 → 本回合还排着几次
var phase := ""      # "ev"＝正在走敌群事件，这时的强制行动单独收一段；别处的强制行动（追击、反击）归外面那次行动
var _forced := {}   # 敌人 → 事件强制出过、还没销掉的那一格
var _done := {}     # 角色 → 本回合出过手
var _muted := {}    # 角色 → 本回合记过「有招被封」
var _open := false   # 这一回合开了还没结
var _killed := {}   # 这一段里被直接挂上死亡状态的（挂之前还有血）
var _start := {}    # 角色（回合开始活着的）→ 那时身上有没有自己付的控制
var _user = null    # 正在出手的我方；null＝不在我方行动里
var _tried := {}    # 本次行动里已经记过的 [敌人, 减益]
var _guess := {}    # 本次行动里先按没挂上记的那一类
var _asked := []     # 最近一次问的有效度 [目标, 状态, 有效度]
var _seal0 := {}    # 角色 → 开战时就封着的


func _init(logic: XBattleLogic) -> void:
	L = logic
	_see()
	for a in L.actors:
		_seal0[a] = _sealed(a)


func key(b) -> String:
	return str(int(b.actor_id)) if b is XActor else "%d:%d" % [L.enemies.find(b), int(b.enemy_id)]


static func _sealed(a) -> int:
	return a.traits_set(XBattler.TRAIT_STYPE_SEAL).size() + a.traits_set(XBattler.TRAIT_SKILL_SEAL).size()


func _all() -> Array:
	return L.actors + L.enemies.filter(func(e): return not bool(e.hidden) or _hp.has(e))


func _see() -> void:
	for b in _all():
		if not _hp.has(b):
			_hp[b] = maxf(0.0, float(b.hp))
			_hp0[b] = _hp[b]
	for e in L.enemies:
		if not _on.has(e):
			_on[e] = _debuffs(e)
		if _hp.has(e):
			_boss(e)


## 这只敌人身上我方挂的减益 → 剩余回合。状态只认战斗逻辑自己记的「我方挂的」（T943）
func _debuffs(e) -> Dictionary:
	var out := {}
	for id in e.state_ids:
		if int(id) != DEAD and e.foe_states_ours.has(id):
			out[str(int(id))] = int(e.state_turns.get(id, 0))
	for p in 8:
		if int(e.buffs[p]) < 0:
			out["b%d" % p] = int(e.buff_turns[p])
	return out


## 战报里这一下往 b 身上打了多少；单下 ≥INST 当即死，返回 -1
static func _shown(logs, b) -> float:
	var sum := 0.0
	for x in logs:
		if x is Array:
			var v := _shown(x, b)
			if v < 0.0:
				return -1.0
			sum += v
		elif x is Dictionary and x.has("target") and is_same(x.target, b):
			var one := 0.0
			if x.get("shown") is Dictionary:
				one = float(x.shown.get("hp", 0.0)) + float(x.get("hit_extra", 0.0))
			elif x.get("hp") is float or x.get("hp") is int:
				one = float(x.hp)
			if one >= INST:
				return -1.0
			sum += absf(one)
	return sum


## 收一段：血差进 cls 那一栏，倒下的记一行
func _take(cls: String, logs: Array, src := "", skill := 0) -> void:
	for b in _all():
		if not _hp.has(b):
			continue
		var d: float = _hp[b] - maxf(0.0, float(b.hp))
		var side: Dictionary = foe if b is XEnemy else ours
		var was: bool = _hp[b] > 0.0
		_hp[b] = maxf(0.0, float(b.hp))
		if d < 0.0:
			side.g -= d
		var c := cls
		if was and b.is_dead():
			var v := _shown(logs, b)
			var sure := v < 0.0 or _killed.has(b)
			if sure:
				c = "i"
			var maybe := not sure and cls != "o" and v < d * 0.5
			if maybe:
				side.q += d
			kills.append([int(L.turn), seq, src if src != "" else _why(b, cls), skill, key(b), "q" if maybe else c])
		if d > 0.0:
			side[c] += d
		if log_on and d != 0.0:
			print("SPLIT|t%d|#%d|%s|%s|%s|%d|%s" % [L.turn, seq, c, src, key(b), roundi(d), skill])
	_killed = {}
	for e in L.enemies:
		var now := _debuffs(e)
		for id in _on.get(e, {}):
			if not now.has(id):
				var ended: bool = int(_on[e][id]) <= 1 and cls != "o" and (cls != "n" or src == key(e))
				_put(id, "dead" if e.is_dead() else "out" if ended else "gone")
		if _user != null:
			for id in now:
				if not _on.get(e, {}).has(id) and not _tried.has([e, id]):
					_put(id, "add")  # 不经战斗逻辑、直接挂的
		_on[e] = now
	_see()


## 回合末倒下的来源：有四栏记账就用它最后那一笔的入口名
func _why(b, cls: String) -> String:
	if b is XEnemy and L.hp_audit != null and L.hp_audit.units.has(b):
		var i := int(L.hp_audit.units[b].idx)
		for k in range(L.hp_audit.rows.size() - 1, -1, -1):
			var r: Dictionary = L.hp_audit.rows[k]
			if int(r.enemy) == i and float(r.loss) > 0.0:
				var k2 := str(r.key).to_ascii_buffer().get_string_from_ascii()
				return cls + ":" + (k2 if k2 == str(r.key) else "row%d" % k)  # 云端收数会丢带中文的字
	return cls


func _put(id, what: String) -> void:
	var k := str(id)
	if not put.has(k):
		put[k] = {"add": 0, "again": 0, "immune": 0, "miss": 0, "gone": 0, "out": 0, "dead": 0}
	put[k][what] += 1


# ---------------- 战斗循环里依次调 ----------------

func turn_started(logs: Array) -> void:
	_take("s", logs)
	phase = "ev"
	_forced = {}
	_done = {}
	_muted = {}
	_open = true
	_start = {}
	_left = {}
	for a in L.actors:
		if a.is_alive():
			_start[a] = not a.self_costs.is_empty()
	for e in L.enemies:
		if e.is_alive() and not bool(e.hidden):
			_left[e] = L.current_order.count(e)
			if _left[e] == 0:
				_point(e, "lost")


func _boss(e) -> Dictionary:
	var k := key(e)
	if not boss.has(k):
		boss[k] = {"main": str(XTianqiElements.enemy_profile(e, L).source) in ["guardian", "hongjun", "yingzi", "knight", "survival", "dungeon_boss"], "can": 0, "act": 0, "lost": 0, "on": {}, "forced": 0, "fail": 0, "took": 0, "fon": {}}
	return boss[k]


func _point(e, what: String) -> void:
	var r := _boss(e)
	r.can += 1
	if what != "":
		r[what] += 1
	for id in _debuffs(e):
		r.on[id] = int(r.on.get(id, 0)) + 1


func before(u, cmd: Array) -> void:
	_take("o", [])
	phase = ""
	seq += 1
	if log_on:
		print("SPLIT_ACT|t%d|#%d|%s|%s|move=%s|states=%s" % [L.turn, seq, key(u), cmd[0].get("id") if cmd[0] is Dictionary else cmd[0], u.can_move(), u.state_ids])
	var real: bool = cmd[0] is Dictionary and not cmd[0].is_empty() and u.is_alive() and u.can_move()
	if u is XEnemy:
		_left[u] = maxi(0, int(_left.get(u, 0)) - 1)
		if cmd[0] == null and int(_forced.get(u, 0)) > 0:
			_forced[u] -= 1  # 这一格被事件强制的招顶掉了，算在 forced 里，不算它该行动没动
		else:
			_point(u, "act" if real else "")
		return
	_user = u
	_tried = {}
	_guess = {}
	if real:
		_done[u] = true
		if _sealed(u) > int(_seal0.get(u, 0)):
			if not _muted.has(u) and _start.has(u):   # 半路复活的这一回合没算进 turns
				_seal(u, "mute")
			_muted[u] = true


func after(u, cmd: Array, logs: Array) -> void:
	_take("n", logs, key(u), int(cmd[0].get("id", 0)) if cmd[0] is Dictionary else 0)
	_user = null
	phase = "ev"
	for e in _left:
		var now := L.current_order.count(e)
		if e.is_alive():
			for _i in maxi(0, int(_left[e]) - now):
				_point(e, "lost")
		_left[e] = now


## 敌群事件强制出招（VPLogic._forced_run_body 转进来）：前后各收一次，单独记在 forced，不算它自己出手
func forced_before(u) -> Dictionary:
	_take("o", [])
	seq += 1
	return _debuffs(u) if u is XEnemy else {}


func forced_after(u, skill: int, logs: Array, cleared: bool, had: Dictionary) -> void:
	if log_on:
		print("SPLIT_FORCED|t%d|#%d|%s|%d|cleared=%s" % [L.turn, seq, key(u), skill, cleared])
	_take("n", logs, key(u), skill)
	if u is XEnemy:
		var r := _boss(u)
		r["fail" if logs.is_empty() else "forced"] += 1
		if not logs.is_empty():
			for id in had:
				r.fon[id] = int(r.fon.get(id, 0)) + 1
		if cleared and int(_forced.get(u, 0)) == 0:
			_forced[u] = 1
			r.took += 1


func events(logs: Array) -> void:
	_take("o", logs)


func turn_ended(logs: Array) -> void:
	_settle(false)
	_take("e", logs)
	phase = "ev"


## 结这一回合每个人的账。over＝打到一半分出胜负了：没轮到的不能算「没出手」
func _settle(over: bool) -> void:
	_open = false
	for a in _start:
		_seal(a, "turns")
		if not _done.has(a):
			_seal(a, "down" if a.is_dead() else "cut" if over else "stuck")
			if _start[a] and not a.is_dead() and not over:
				_seal(a, "self")


func _seal(a, what: String) -> void:
	var k := key(a)
	if not seal.has(k):
		seal[k] = {"turns": 0, "stuck": 0, "down": 0, "mute": 0, "self": 0, "cut": 0}
	seal[k][what] += 1


# ---------------- VPLogic 里转进来的：我方行动里往敌人身上挂 ----------------

## 掷之前问到的有效度，先记着；选招估值也会问，紧接着真掷了才算试过一次（rolled）
func rate(b, id: int, r: float) -> void:
	_asked = [b, id, r]


func rolled() -> void:
	if _asked.is_empty():
		return
	var b = _asked[0]
	var id: int = _asked[1]
	var r: float = _asked[2]
	_asked = []
	if _user == null or not (b is XEnemy) or id == DEAD or _tried.has([b, str(id)]):
		return
	if log_on:
		print("SPLIT_RATE|t%d|#%d|%d|%s|resist=%s" % [L.turn, seq, id, r, b.traits_set(XBattler.TRAIT_STATE_RESIST).has(id)])
	var no: bool = r <= 0.0 or b.traits_set(XBattler.TRAIT_STATE_RESIST).has(id)
	_tried[[b, str(id)]] = true
	var what := "immune" if no else "miss"
	_guess[[b, str(id)]] = what
	_put(id, what)  # 挂上了由 added 改回来


## 直接挂死亡状态之前：身上还有血就是明确的即死
func killing(b, id: int) -> void:
	if id == DEAD and float(b.hp) > 0.0 and not b.state_ids.has(DEAD):
		_killed[b] = true


func added(b, id: int, had: bool) -> void:
	if _user == null or not (b is XEnemy) or id == DEAD:
		return
	var swap := XTianqiSkills.boss_add(b, id)  # 首领上换成另一个状态
	var real := swap if swap > 0 else id
	if _guess.has([b, str(id)]):
		put[str(id)][_guess[[b, str(id)]]] -= 1
		_guess.erase([b, str(id)])
	_tried[[b, str(id)]] = true
	_tried[[b, str(real)]] = true
	if b.state_ids.has(real):
		_put(real, "again" if had else "add")
	elif b.is_alive():
		_put(id, "immune")


func debuffed(b, pid: int, had: bool, ok: bool) -> void:
	if _user == null or not (b is XEnemy):
		return
	_tried[[b, "b%d" % pid]] = true
	if ok and int(b.buffs[pid]) < 0:
		_put("b%d" % pid, "again" if had else "add")
	else:
		_put("b%d" % pid, "immune" if ok or b.debuff_rate(pid) <= 0.0 else "miss")


func done() -> Dictionary:
	if _open:
		_settle(true)
	_take("o", [])
	var out := {"kills": kills, "boss": boss, "mob_only": not boss.values().any(func(r): return r.main), "put": put, "seal": seal, "acts": seq}
	for side in [["foe", foe, true], ["ours", ours, false]]:
		var bal := 0.0
		for b in _hp:
			if (b is XEnemy) == side[2]:
				bal += _hp0[b] - _hp[b]
		var r: Dictionary = side[1]
		bal += r.g - r.n - r.i - r.e - r.s - r.o
		var row := {"bal": roundi(bal)}
		for k in r:
			row[k] = roundi(r[k])
		out[side[0]] = row
	return out
