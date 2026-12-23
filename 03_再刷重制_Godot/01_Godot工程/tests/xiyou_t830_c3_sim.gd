extends Node
## T834（T830-C3）真实掷法的场数：三个固定种子，全部计入。
## 一、28 层西天／小西天王者整趟（固定首领：随机头目＝1：2），典型队 +133%，从零开始到 10 个部位都有一件不朽要几场。
##    通用掉落走 pieces／roll_grade／pick，招牌走 drop_chances 的行＋roll_signature（递增概率、每只怪单独累计）。面板概率另按容斥算一遍做对照。
## 二、绝世、神话收藏、按敌群挂的极光剑一：真实 troop_drops 连打几十万场，平均几场一件。
## 三、稀有款三档：真实 roll_signature，平均几场一件。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const DIFFS := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]
const SEEDS := [202612341, 202612342, 202612343]
const TRIALS := 300
## 方案目标（面板概率算的场数），和定稿复核按真实掷法量的场数
const PLAN := {"xunchang": 103.0, "jianxian": 93.8, "jiusi": 93.2, "lianyu": 92.0, "zhengdao": 90.7}
const V08_ZERO := {"xunchang": 178.8, "jianxian": 162.6}
const V08_100 := {"xunchang": 107.5, "jianxian": 97.8}

var results: Array = []
var _tiers: Array = []


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	var kit := Kit.new("xiyou_t830_c3_sim")
	var old_roll := XEnemy.force_roll
	_tiers = XTianqiDrop.table().bonus.tiers
	XEnemy.force_roll = 100.0
	_full_set()
	_epics()
	_rare()
	XEnemy.force_roll = old_roll
	XTianqiDrop.table().bonus["tiers"] = _tiers
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _state(diff: String, b: float) -> XState:
	var s := Kit.new_game(diff)
	s.battle_members()[0].learn_skill(509)
	XTianqiDrop.table().bonus["tiers"] = [[1000, b]]
	if absf(XTianqiDrop.party_bonus(s) - b) > 0.001:
		_check("bonus_knob_%d" % int(b), false, XTianqiDrop.party_bonus(s))
	s.map_id = 208
	s.set_variable(XDungeon.VAR_INSIDE, 1)
	s.set_variable(XDungeon.VAR_TIER, 4)
	return s


func _slot(kind: int, id: int) -> int:
	return XTianqiDrop.REG_SLOTS_10.find(1 if kind == 2 else int(XDB.rec("Armors", id).get("etypeId", 0)))


## 20 只怪的不朽招牌行 [[权重, [[部位, 键, 概率, 精细], …]], …]，概率来自真实入口 drop_chances
func _rows(s: XState) -> Array:
	var lg := XBattleLogic.new()
	lg.setup(695, s)
	var out := []
	for group in [[814, range(815, 824)], [825, range(826, 835)]]:
		for eid in [group[0]] + group[1]:
			var list := []
			for c in lg.drop_chances(XEnemy.new().setup(eid, 1)):
				if int(c.kind) >= 2 and XQuality.grade(XDB.rec("Weapons" if int(c.kind) == 2 else "Armors", int(c.id))) == 5 and _slot(int(c.kind), int(c.id)) >= 0:
					list.append([_slot(int(c.kind), int(c.id)), str(c.sig), float(c.chance), bool(c.get("fine", false))])
			out.append([1.0 / 6.0 if eid == group[0] else 1.0 / 27.0, list])
	lg.end_battle(1)
	return out


## 面板概率的精确期望（容斥）
func _exact(s: XState, foes: Array) -> float:
	var n := XTianqiDrop.pieces(s, 28)
	var k := floori(n)
	var frac := n - k
	var imm := float(XTianqiDrop.f26_30_probs(s, XTianqiDrop.dungeon_up(s))[2])
	var sc := XTianqiDrop.slot_candidates(28, 5)
	var sum := 0.0
	for mask in range(1, 1024):
		var share := 0.0
		for i in 10:
			if mask >> i & 1:
				share += float(sc.weights[sc.slots.find(XTianqiDrop.REG_SLOTS_10[i])]) / float(sc.total)
		var q := 1.0 - imm * share
		var gen := (1.0 - frac) * pow(q, k) + frac * pow(q, k + 1)
		var miss := 0.0
		for f in foes:
			var m: float = f[0]
			for r in f[1]:
				if mask >> int(r[0]) & 1:
					m *= 1.0 - float(r[2])
			miss += m
		var bits := 0
		for i in 10:
			bits += mask >> i & 1
		sum += (1.0 if bits % 2 == 1 else -1.0) / (1.0 - gen * miss)
	return sum


func _full_set() -> void:
	var prev := [INF, INF, INF]
	var fall := true
	for d in DIFFS:
		var line := []
		for b in [0.0, 100.0, 133.0]:
			var sb := _state(d, b)
			line.append(_exact(sb, _rows(sb)))
		for i in 3:
			fall = fall and line[i] < prev[i]
		prev = line
		_check("ac1_panel_%s" % d, line[2] >= 90.0 and line[2] <= 110.0 and absf(line[2] / float(PLAN[d]) - 1.0) < 0.01, line)
		if V08_ZERO.has(d):
			_check("ac1_not_slower_%s" % d, line[0] <= float(V08_ZERO[d]) and line[1] <= float(V08_100[d]) * 1.1, line)
		# 真实掷法
		var s := _state(d, 133.0)
		var foes := _rows(s)
		var n := XTianqiDrop.pieces(s, 28)
		var k := floori(n)
		var up := XTianqiDrop.dungeon_up(s)
		var means := []
		for sd in SEEDS:
			var rng := RandomNumberGenerator.new()
			rng.seed = sd
			var total := 0
			for _t in TRIALS:
				var acct := XTianqiDrop.store(s)
				acct["pity"] = {}
				acct["seed"] = rng.randi()
				var mask := 0
				while mask != 1023:
					total += 1
					for _j in k + (1 if rng.randf() < n - k else 0):
						if XTianqiDrop.roll_grade(28, rng.randf(), up, s) == 5:
							var got := XTianqiDrop.pick(s, 28, 5, [], rng.randf(), rng.randf(), rng.randf())
							mask |= 1 << _slot(int(got.kind), int(got.id))
					var x := rng.randf()
					var foe: Array = foes[-1]
					for f in foes:
						x -= float(f[0])
						if x < 0.0:
							foe = f
							break
					for r in foe[1]:
						if XTianqiDrop.roll_signature(s, r[1], r[2], r[3]):
							mask |= 1 << int(r[0])
			means.append(snappedf(float(total) / TRIALS, 0.1))
		var avg := (float(means[0]) + float(means[1]) + float(means[2])) / 3.0
		print("C3_SET ", d, " plan=", PLAN[d], " panel=", snappedf(line[2], 0.1), " real=", snappedf(avg, 0.1), " seeds=", means, " panel0=", snappedf(line[0], 0.1), " panel100=", snappedf(line[1], 0.1))
		_check("ac1_real_%s" % d, avg >= 90.0 and avg <= 115.0, means)
	_check("ac1_harder_not_slower", fall)


func _epics() -> void:
	# [敌群, 每个种子几场, {编号: 理论几场一件}]
	for c in [[830, 200000, {4486: 2500.0, 4538: 2000.0, 4536: 2000.0, 2011: 1000.0, 4002: 499.7}], [125, 80000, {2003: 1250.0}], [724, 80000, {4279: 1000.0}], [604, 80000, {4483: 1000.0}], [622, 80000, {7998: 1000.0}], [695, 80000, {7997: 1000.0}]]:
		var hits := {}
		var per := {}
		for sd in SEEDS:
			var s := _state("zhengdao", 0.0)
			s.map_id = 148
			XTianqiDrop.store(s)["seed"] = sd
			var rng := RandomNumberGenerator.new()
			rng.seed = sd * 1000 + int(c[0])  # 每组敌群一串不同的随机数
			var roll := func(): return rng.randf()
			var one := {}
			for _i in int(c[1]):
				for d in XTianqiDrop.troop_drops(s, c[0], 0, 1.0, 1.0, roll):
					one[int(d.id)] = int(one.get(int(d.id), 0)) + 1
			for id in c[2]:
				hits[id] = int(hits.get(id, 0)) + int(one.get(id, 0))
				per[id] = per.get(id, []) + [roundi(float(c[1]) / maxf(1.0, float(one.get(id, 0))))]
		for id in c[2]:
			var want: float = float(c[1]) * SEEDS.size() / float(c[2][id])
			print("C3_EPIC ", id, " troop=", c[0], " plan=", c[2][id], " real=", snappedf(float(c[1]) * SEEDS.size() / maxf(1.0, hits[id]), 1.0), " seeds=", per[id])
			_check("epic_mean_%d" % id, absf(float(hits[id]) - want) < 4.0 * sqrt(want), [hits[id], want])


func _rare() -> void:
	var s := _state("xunchang", 133.0)
	var half := XTianqiDrop.half_mult(s)
	for c in [["2A", 0.0015, 0.0025, 489.9], ["2B", 0.002, 0.0035, 367.3], ["2C", 0.0025, 0.004, 294.7]]:
		var p := minf(c[2], c[1] * half)
		var per := []
		var hits := 0
		for sd in SEEDS:
			XTianqiDrop.store(s)["seed"] = sd
			XTianqiDrop.store(s)["pity"] = {}
			var n := 0
			for _i in 150000:
				n += int(XTianqiDrop.roll_signature(s, "1:3:1", p, true))
			hits += n
			per.append(roundi(150000.0 / n))
		var mean := 450000.0 / hits
		print("C3_RARE ", c[0], " plan=", c[3], " real=", snappedf(mean, 0.1), " seeds=", per)
		_check("rare_mean_" + c[0], absf(mean / float(c[3]) - 1.0) < 0.07, [mean, per])
