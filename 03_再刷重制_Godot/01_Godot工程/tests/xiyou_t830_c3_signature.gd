extends Node
## T834（T830-C3 招牌装、二档稀有款、绝世和神话收藏、按敌群挂的极光剑一，XTianqiDrop.SIGNATURE_V10）。期望值在这里按方案 3.3～3.5 另写一遍，不借 drop_table.json 当答案。
## 一、名单：72 件＋命运骰子和规则算出来的一致；28 层 47 件随机头目不朽不在里面。
## 二、普通招牌 2,909 行 × 五档 × 六种加成：区间、硬顶对，没有一行比 v0.8 或 C2 容易；点名 7 行零加成不变；1% 那批五档不倒挂。
## 三、稀有款只吃一半加成、不吃难度，步长精细取整，三档场数对；真实入口和图鉴同一套数。
## 四、绝世：倒下即发的锁开着、关着都真的进背包；T720 两只怪也只掷一次；不吃加成、不吃难度、不记账；大厅再挑战按地图和标记认。
## 五、极光剑一：31 层 7 个敌群，名单外为 0，整张名单共用一份累计。D492 四件神话收藏：每场 0.1%，四处敌群各挂各的，剑道首领身上那两行照旧。
## 六、来源：嘶风逐日驹·洪荒有来源；启封里每件会掉的装备都查一遍，没来源的只能是 v0.3 定了不出的 8 件教派神话。
## 七、开关关掉逐行回 C2；西游档一个数都不变。
## 真实掷法的场数在 xiyou_t830_c3_sim。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const DIFFS := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]
const BONUSES := [0.0, 75.0, 100.0, 133.0, 206.0, 300.0]
const OLD_DIFF := [1.0, 1.1, 1.3, 1.5, 1.8]
const NEW_DIFF := [1.0, 1.1, 1.18, 1.26, 1.35]
const OLD_RANGE := {3: [0.03, 0.1], 4: [0.02, 0.06], 5: [0.01, 0.03], 6: [0.005, 0.02]}
## 品质 → 五档 [下限, 上限, 硬顶]
const WANT := {
	3: [[0.03, 0.1, 0.2], [0.03, 0.1, 0.215], [0.03, 0.085, 0.18], [0.03, 0.08, 0.17], [0.03, 0.075, 0.16]],
	4: [[0.02, 0.06, 0.12], [0.02, 0.06, 0.13], [0.02, 0.052, 0.105], [0.02, 0.048, 0.096], [0.02, 0.045, 0.09]],
	5: [[0.01, 0.03, 0.06], [0.01, 0.03, 0.065], [0.0094, 0.026, 0.056], [0.0088, 0.024, 0.055], [0.0083, 0.023, 0.055]],
	6: [[0.0025, 0.008, 0.016], [0.0025, 0.008, 0.017], [0.0025, 0.008, 0.016], [0.0025, 0.008, 0.016], [0.0025, 0.008, 0.016]],
}
const RARE_P := {"2A": [0.0015, 0.0025], "2B": [0.002, 0.0035], "2C": [0.0025, 0.004]}
## 不按稀有款算的：按敌群挂的、只留必掉的、别处有必掉来源的 5 件、单列的
const MOVED := ["3:4486", "3:4538", "3:4536", "2:2003", "3:4279", "2:2011", "3:4483", "2:4002", "3:7989"]
const RAW_ONLY := ["2:1913", "2:1867", "2:1868", "2:1869", "3:4331"]
const SEVEN := ["3:340", "3:1729", "3:835", "2:961", "3:3602", "3:3603", "2:1512"]
const F31 := [125, 126, 816, 817, 818, 830, 831]
## 28 层 18 只随机头目
const HEADS := [815, 816, 817, 818, 819, 820, 821, 822, 823, 826, 827, 828, 829, 830, 831, 832, 833, 834]
## 有意不出的：8 件教派神话，出处是掉率重设计 v0.3（教派页在启封不出，不进常规掉落；协调 12-22 照此定）。多一件少一件都报错
const NO_SOURCE := {
	"2:2001": "31 层教派神话：教派页在启封不出", "2:2002": "同上", "2:2004": "同上",
	"3:4531": "同上", "3:4532": "同上", "3:4533": "同上", "3:4534": "同上", "3:4535": "同上",
}

var results: Array = []
var kit: Kit
var rows: Array = []      # [敌人号, 种类, 编号, 原表概率, 品质, "种类:编号"]
var enemies: Array = []
var _tiers: Array = []


class FixedStream extends XRandomStream:
	var value := 0.999
	var by_reason := {}
	var asked := {}
	func _take(kind: String, reason: String, _event_key: String):
		draws += 1
		asked[reason] = int(asked.get(reason, 0)) + 1
		if kind != "float":
			return 2147483648
		return float(by_reason.get(reason, value))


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
	kit = Kit.new("xiyou_t830_c3_signature")
	var old_roll := XEnemy.force_roll
	var old_popup := XConfig.flag("MOG_TrPopUpBattle_Key")
	_tiers = XTianqiDrop.table().bonus.tiers
	XEnemy.force_roll = 100.0
	_collect()
	_lists()
	_signature_rows()
	_rare_rows()
	_epic_path()
	_epic_places()
	_mounts()
	_sources()
	_switch_off()
	_xiyou()
	XEnemy.force_roll = old_roll
	XConfig.set_flag("MOG_TrPopUpBattle_Key", old_popup)
	XTianqiDrop.table().bonus["tiers"] = _tiers
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail).left(900))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _collect() -> void:
	_state(DIFFS[0], 0.0)  # T928：有 15 件在启封里升了不朽，品质要在启封存档里读
	for e in XDB.table("Enemies"):
		if not e is Dictionary or int(e.get("id", 0)) <= 0:
			continue
		enemies.append(XEnemy.new().setup(int(e.id), 1))
		for d in e.get("dropItems", []):
			if int(d.kind) > 0 and float(d.denominator) > 0.0:
				_add_row(int(e.id), int(d.kind), int(d.dataId), 1.0 / float(d.denominator))
		for x in XBattleLogic._extra_drops(e):
			_add_row(int(e.id), int(x.kind), int(x.id), float(x.rate))


func _add_row(eid: int, kind: int, id: int, raw: float) -> void:
	rows.append([eid, kind, id, raw, XQuality.grade(_rec(kind, id)) if kind >= 2 else -1, "%d:%d" % [kind, id]])


func _rec(kind: int, id: int) -> Dictionary:
	return XDB.rec("Weapons" if kind == 2 else "Armors", id)


func _set_bonus(s: XState, b: float) -> void:
	XTianqiDrop.table().bonus["tiers"] = [[1000, b]]
	if absf(XTianqiDrop.party_bonus(s) - b) > 0.001:
		_check("bonus_knob_%d" % int(b), false, XTianqiDrop.party_bonus(s))


func _state(diff: String, b := 0.0) -> XState:
	var s := Kit.new_game(diff)
	s.battle_members()[0].learn_skill(509)
	_set_bonus(s, b)
	return s


func _logic(s: XState, troop := 0, fixed: FixedStream = null) -> XBattleLogic:
	if troop == 0:
		s.map_id = 5
		troop = int(XDB.map(5).encounterList[0].troopId)
	var lg := XBattleLogic.new()
	var rand := XBattleRandom.create("0000000000008341")
	if fixed != null:
		fixed.domain = "reward"
		rand.reward = fixed
	lg.setup(troop, s, rand)
	return lg


func _new_party(b: float) -> float:
	return 1.0 + minf(95.0, b * 155.0 / (b + 155.0)) / 100.0 if b > 0.0 else 1.0


func _old_party(b: float) -> float:
	return 1.0 + b * 200.0 / (b + 200.0) / 100.0


func _chance(s: XState, r: Array, m: Array, half: float) -> float:
	return XTianqiDrop.row_chance(s, r[1], r[2], r[3], r[0], m, half)


func _deleted(r: Array) -> bool:
	return r[1] == 3 and XTianqiGear.deleted_armor(r[2])


func _rare_keys() -> Dictionary:
	var out := {}
	for t in XTianqiDrop.table().v10.signature.rare2:
		for x in XTianqiDrop.table().v10.signature.rare2[t].gear:
			out["%d:%d" % [int(x[0]), int(x[1])]] = t
	return out


# ---- 一 ----
func _lists() -> void:
	var got := _rare_keys()
	var want := {"3:4521": "2A", "3:4473": "2D", "2:8315": "2C", "2:8316": "2C"}  # 8315、8316 是 T932 新增号，不在原表，跟同图 28 层旧武器同档
	var heads := {}
	for r in rows:
		if HEADS.has(r[0]) and r[1] >= 2 and r[4] == 5 and not _deleted(r) and r[5] != "3:4331":
			heads[r[5]] = true
	for r in rows:
		if r[1] < 2 or _deleted(r) or heads.has(r[5]) or MOVED.has(r[5]) or RAW_ONLY.has(r[5]) or want.has(r[5]):
			continue
		if r[5] in ["3:7997", "3:7998"]:
			continue  # D492 神话收藏：剑道首领身上那行照原表 × 底率，不算稀有款
		var best := XTianqiDrop.best_non_sure_rate(r[1], r[2])
		var rec := _rec(r[1], r[2])
		if best <= 0.0 or best >= 0.002 - 1e-12 or str(rec.name) == "" or XEquipment._req_actors_re.search(str(rec.get("note", ""))) != null:
			continue  # 没名字的是占位数据（A6001、W1937）
		want[r[5]] = "2A" if best <= 0.0005 + 1e-12 else ("2B" if r[4] <= 4 else "2C")
	var n := {}
	for k in got:
		n[got[k]] = int(n.get(got[k], 0)) + 1
	_check("rare_list_same_as_rule", got == want, [got.keys().filter(func(k): return want.get(k) != got[k]), want.keys().filter(func(k): return got.get(k) != want[k])])
	_check("rare_list_counts", n == {"2A": 11, "2B": 21, "2C": 43, "2D": 1}, n)
	_check("heads_47_not_rare", heads.size() == 47 and heads.keys().all(func(k): return not got.has(k)), heads.size())
	var lonely := rows.filter(func(r): return heads.has(r[5]) and not HEADS.has(r[0]))
	_check("heads_47_only_on_heads", lonely.is_empty(), lonely)


# ---- 二 ----
func _signature_rows() -> void:
	var rare := _rare_keys()
	var norm := rows.filter(func(r): return r[1] >= 2 and r[3] < 1.0 and r[4] >= 3 and r[4] <= 5 and not _deleted(r) and not rare.has(r[5]) and not MOVED.has(r[5]) and not RAW_ONLY.has(r[5]) and str(_rec(r[1], r[2]).name) != "")
	var junk := rows.filter(func(r): return r[1] >= 2 and r[4] >= 3 and str(_rec(r[1], r[2]).name) == "").size()
	_check("normal_rows_2909", norm.size() + junk == 2909, [norm.size(), junk])
	var bad := {"value": [], "v08": [], "c2": [], "seven": [], "head": [], "invert": []}
	var seven_seen := {}
	var head_rows := 0
	for b in BONUSES:
		var prev := {}
		for di in 5:
			var s := _state(DIFFS[di], b)
			var m := XTianqiDrop.row_mults(s)
			var half := XTianqiDrop.half_mult(s)
			for i in norm.size():
				var r: Array = norm[i]
				var w: Array = WANT[r[4]][di]
				var p := _chance(s, r, m, half)
				var want := minf(w[2], clampf(r[3], w[0], w[1]) * _new_party(b) * NEW_DIFF[di])
				if absf(p - want) > 1e-9:
					bad.value.append([r, DIFFS[di], b, p, want])
				var o: Array = OLD_RANGE[r[4]]
				var c2 := clampf(r[3], o[0], o[1])
				if p > minf(1.0, c2 * _old_party(b) * OLD_DIFF[di]) + 1e-12:
					bad.v08.append([r, DIFFS[di], b, p])
				if p > minf(1.0, c2 * _new_party(b) * NEW_DIFF[di]) + 1e-12:
					bad.c2.append([r, DIFFS[di], b, p])
				if SEVEN.has(r[5]) and di < 2 and b == 0.0:
					seven_seen[r[5]] = true
					if absf(p - c2 * OLD_DIFF[di]) > 1e-12:
						bad.seven.append([r, DIFFS[di], p])
				if HEADS.has(r[0]) and r[4] == 5:
					head_rows += 1
					if di == 0 and b == 0.0 and absf(p - 0.01) > 1e-12:
						bad.head.append([r, p])
				if r[4] == 5 and r[3] <= 0.0083:
					if di > 0 and p < float(prev[i]) * 0.999:  # 炼狱 0.0088×1.26 比九死 0.0094×1.18 少万分之四，是方案给的数取整，不算倒挂
						bad.invert.append([r, DIFFS[di], b, p, prev[i]])
					prev[i] = p
	for k in bad:
		_check("normal_" + k, bad[k].is_empty(), [bad[k].size(), bad[k].slice(0, 3)])
	_check("seven_all_seen", seven_seen.size() == 7, seven_seen.keys())
	_check("heads_rows_47", head_rows == 47 * 30, head_rows)


# ---- 三 ----
func _mean(p: float) -> float:
	var c := XTianqiDrop.prd_step(p, true)
	var alive := 1.0
	var sum := 0.0
	var n := 1
	while alive > 1e-13 and n < 200000:
		sum += alive
		alive *= 1.0 - minf(1.0, c * n)
		n += 1
	return sum


func _rare_rows() -> void:
	var rare := _rare_keys()
	var bad := []
	var n := 0
	for b in BONUSES:
		for d in ["xunchang", "zhengdao"]:
			var s := _state(d, b)
			var m := XTianqiDrop.row_mults(s)
			var half := XTianqiDrop.half_mult(s)
			for r in rows:
				if r[1] < 2 or r[3] >= 1.0:
					continue
				var want := -1.0
				if rare.has(r[5]):
					var t: Array = RARE_P[rare[r[5]]] if rare[r[5]] != "2D" else [0.001, 0.0018]
					want = minf(t[1], t[0] * (1.0 + (_new_party(b) - 1.0) * 0.5))
				elif RAW_ONLY.has(r[5]):
					want = r[3] * 0.2 * _new_party(b) * NEW_DIFF[DIFFS.find(d)]
				if want >= 0.0:
					n += 1
					if absf(_chance(s, r, m, half) - want) > 1e-9:
						bad.append([r, d, b, _chance(s, r, m, half), want])
	_check("rare_and_raw_only_rows", n > 1000 and bad.is_empty(), [n, bad.slice(0, 4)])
	for w in [[0.0015, 0.0025, [666, 490, 463, 452]], [0.002, 0.0035, [500, 367, 347, 339]], [0.0025, 0.004, [400, 295, 277, 271]]]:
		var chain := [0.0, 133.0, 206.0, 300.0].map(func(b): return _mean(minf(w[1], w[0] * (1.0 + (_new_party(b) - 1.0) * 0.5))))
		_check("rare_mean_%d" % int(w[0] * 100000), range(4).all(func(i): return absf(chain[i] / float(w[2][i]) - 1.0) < 0.01), chain)
	# 真实入口：命运骰子四只怪、麒麟啸风甲与绝世的旧行
	var s2 := _state("zhengdao", 133.0)
	var lg := _logic(s2)
	_set_bonus(s2, 133.0)
	var dice := 0
	var dice_bad := []
	var leaked := []
	var preview_bad := []
	for e in enemies:
		var real := {}
		for c in lg.drop_chances(e) :
			var k := "%d:%d" % [int(c.kind), int(c.id)]
			real[k] = maxf(float(real.get(k, 0.0)), float(c.chance))
			if k == "3:4521":
				dice += 1
				if absf(float(c.chance) - 0.0015 * (1.0 + (_new_party(133.0) - 1.0) * 0.5)) > 1e-9 or not c.get("fine", false):
					dice_bad.append(c)
			if MOVED.has(k) and float(c.chance) < 1.0:
				leaked.append([e.enemy_id, k, c.chance])
		for c in lg.drop_chances(e, true):
			if MOVED.has("%d:%d" % [int(c.kind), int(c.id)]) and float(c.chance) < 1.0:
				leaked.append([e.enemy_id, "all", c.id])
		for c in XMapTransfer.drops(s2, e.data()):
			var k := "%d:%d" % [int(c.kind), int(c.id)]
			if rare.has(k) and float(c.rate) < 100.0 and absf(float(c.rate) - float(real.get(k, 0.0)) * 100.0) > 0.00051:
				preview_bad.append([e.enemy_id, k, c.rate, real.get(k)])
	_check("dice_on_four_enemies", dice == 4 and dice_bad.is_empty(), [dice, dice_bad])
	_check("moved_rows_gone_from_enemies", leaked.is_empty(), leaked.slice(0, 5))
	_check("rare_preview_same", preview_bad.is_empty(), preview_bad.slice(0, 5))
	var sure := [[983, "3:4473"], [2019, "3:7989"], [858, "2:1913"], [980, "2:1867"], [981, "2:1868"], [981, "2:1869"], [980, "3:4331"]]
	_check("sure_rows_kept", sure.all(func(x): return lg.drop_chances(enemies.filter(func(e): return e.enemy_id == x[0])[0]).any(func(c): return "%d:%d" % [int(c.kind), int(c.id)] == x[1] and float(c.chance) == 1.0)))
	# 白马 A4472：不在通用掉落的 10 个部位里，怪物表四行留着，照原表 × 底率
	var white := []
	var low_off := {}
	var mg := float(XTianqiDrop.row_mults(s2)[1])
	for r in rows:
		if r[1] == 3 and r[3] < 1.0 and XTianqiDrop.off_slot_low(3, r[2]) and not MOVED.has(r[5]) and str(_rec(3, r[2]).name) != "":
			low_off[r[5]] = true
	for e in enemies:
		for c in lg.drop_chances(e):
			if int(c.kind) == 3 and int(c.id) == 4472:
				white.append([e.enemy_id, snappedf(float(c.chance) / mg, 1e-9)])
	_check("white_horse_rows_back", low_off.size() == 3 and low_off.has("3:4472") and low_off.has("3:7997") and low_off.has("3:7998") and white == [[299, 0.0002], [300, 0.001], [301, 0.004], [302, 0.02]], [low_off, white])
	# 荒年也减稀有款，减完再夹顶
	_check("famine_on_rare", absf(XTianqiDrop.row_chance(s2, 3, 4521, 0.0005, 599, XTianqiDrop.row_mults(s2), 10.0, 0.5) - 0.0025) < 1e-12
		and absf(XTianqiDrop.row_chance(s2, 3, 4521, 0.0005, 599, XTianqiDrop.row_mults(s2), 1.0, 0.5) - 0.00075) < 1e-12)
	lg.end_battle(1)


# ---- 四 ----
func _kill_all(lg: XBattleLogic) -> void:
	for e in lg.enemies:
		e.hp = 0.0
		if not e.state_ids.has(1):
			e.add_new_state(1)


func _count(s: XState, kind: String, id: int) -> int:
	return s.gear.filter(func(g): return str(g.kind) == kind and int(g.base) == id).size()


## 打一场：敌群、地图、掉落动画开关、绝世的随机数；返回 [状态, 战斗, 取数流, 结算]
func _fight(diff: String, troop: int, map_id: int, popup: bool, epic_roll: float, prep := Callable()) -> Array:
	XConfig.set_flag("MOG_TrPopUpBattle_Key", popup)
	var s := _state(diff, 300.0)
	s.map_id = map_id
	if prep.is_valid():
		prep.call(s)
	var fx := FixedStream.new()
	fx.by_reason = {"tianqi_epic": epic_roll}
	var lg := _logic(s, troop, fx)
	_kill_all(lg)
	lg.resolve_collapses()
	var r := {}
	for _i in 3:
		r = lg.rewards()  # 结算会被多处调用，结果要一样、只掷一次
	lg.grant(r)
	lg.grant(r)
	return [s, lg, fx, r]


func _epic_path() -> void:
	# T720 两只怪、T830 一只：掉落动画开着（倒下即发的锁会上）和关着，都要进背包、只进一件
	for c in [["zhengdao", 720, 211, true, 2], ["zhengdao", 720, 211, false, 2], ["lianyu", 830, 148, true, 4], ["lianyu", 830, 148, false, 4]]:
		var f := _fight(c[0], c[1], c[2], c[3], 0.0)
		var s: XState = f[0]
		var lg: XBattleLogic = f[1]
		var tag := "epic_%d_%s" % [c[1], "popup" if c[3] else "plain"]
		_check(tag + "_in_bag_once", _count(s, "armor", 4486) == 1 and _count(s, "armor", 4538) == 1 and _count(s, "armor", 4536) == (1 if c[1] == 830 else 0),
			[_count(s, "armor", 4486), _count(s, "armor", 4538), _count(s, "armor", 4536)])
		_check(tag + "_one_draw_each", int(f[2].asked.get("tianqi_epic", 0)) == c[4], f[2].asked)
		_check(tag + "_shown_in_result", f[3].drops.filter(func(d): return d.get("tq_troop", false) and int(d.id) == 4486).size() == 1)
		if c[3] and c[1] == 720:
			_check(tag + "_lock_really_on", lg.advance_loot_on_collapse and lg.enemies.size() == 2, [lg.drop_lock, lg.enemies.size()])
		_check(tag + "_no_pity", XTianqiDrop.store(s).pity.keys().all(func(k): return not (str(k).ends_with(":3:4486") or str(k).ends_with(":3:4538") or str(k).ends_with(":3:4536") or str(k) in ["troop:3:4486", "troop:3:4538", "troop:3:4536"])), XTianqiDrop.store(s).pity.keys())
		lg.end_battle(0)
	# 锁真的上了的那条路：先塞一件倒下就发的东西，绝世照样进背包，锁住的东西不重发
	XConfig.set_flag("MOG_TrPopUpBattle_Key", true)
	var s3 := _state("zhengdao")
	s3.map_id = 148
	var fx := FixedStream.new()
	fx.by_reason = {"tianqi_epic": 0.0}
	var lg3 := _logic(s3, 126, fx)
	_kill_all(lg3)
	lg3.resolve_collapses()  # T126 的寒冰巨剑必掉
	var sword := _count(s3, "weapon", 1913)
	var early := _count(s3, "armor", 4486)
	lg3.grant(lg3.rewards())
	_check("epic_with_drop_lock", lg3.drop_lock and sword == 1 and early == 0 and _count(s3, "armor", 4486) == 1 and _count(s3, "weapon", 1913) == 1,
		[lg3.drop_lock, sword, early, _count(s3, "armor", 4486), _count(s3, "weapon", 1913)])
	lg3.end_battle(0)
	# D492 四件神话收藏：真打一场进背包，难度最低也出，挂机屏蔽开着也不丢（三匹坐骑的数据品质是普通）
	for c in [[125, 148, "weapon", 2011], [604, 210, "armor", 4483], [622, 210, "armor", 7998], [695, 208, "armor", 7997]]:
		for v in [[0.000999, 1], [0.001, 0]]:
			var f := _fight("xunchang", c[0], c[1], true, v[0], func(st):
				XHangUp.ready_start(st, true, Vector2i.ZERO)
				XHangUp.settings(st).DropShield = true)
			_check("d492_%d_edge_%d" % [c[3], v[1]], _count(f[0], c[2], c[3]) == v[1], _count(f[0], c[2], c[3]))
			f[1].end_battle(0)
			XHangUp.clear(f[0])
	# 界限：随机数刚到概率就不中；加成、难度都不影响
	for v in [[0.000399, 1], [0.0004, 0]]:
		var f := _fight("zhengdao", 125, 148, true, v[0])
		_check("epic_edge_%d" % v[1], _count(f[0], "armor", 4486) == v[1] and _count(f[0], "armor", 4538) == 1 and _count(f[0], "weapon", 2003) == 1)
		f[1].end_battle(0)
	# 挂机屏蔽、品质屏蔽都开着也不丢
	var hang := _fight("zhengdao", 125, 148, true, 0.0, func(s):
		XHangUp.ready_start(s, true, Vector2i.ZERO)
		XHangUp.settings(s).DropShield = true
		for i in s.pingbi_quality.size():
			s.pingbi_quality[i] = true)
	_check("epic_not_shielded", _count(hang[0], "armor", 4486) == 1 and _count(hang[0], "armor", 4538) == 1)
	hang[1].end_battle(0)
	XHangUp.clear(hang[0])


func _epics(s: XState, troop: int, rechallenge := 0) -> Array:
	return XTianqiDrop.troop_drops(s, troop, rechallenge, 1.0, 1.0, func(): return 0.0).filter(func(d): return not d.has("sig")).map(func(d): return int(d.id))


func _epic_places() -> void:
	var want := {}
	for t in F31 + range(717, 723) + range(724, 730):
		want[t] = [4538]
	for t in range(724, 730):
		want[t].append(4279)
	for t in [830, 2013, 2019]:
		want[t] = want.get(t, []) + [4536]
	for t in [125, 816]:
		want[t] = want[t] + [2003]
	for t in F31:
		want[t] = want[t] + [2011]
	for t in [603, 604, 605]:
		want[t] = [4483]
	for t in [614, 622, 630, 638]:
		want[t] = [7998]
	for t in [695, 706]:
		want[t] = [7997]
	for d in DIFFS:
		var s := _state(d)
		s.map_id = 148
		var bad := []
		for t in XDB.table("Troops"):
			if not t is Dictionary:
				continue
			var id := int(t.id)
			var w: Array = want.get(id, []).duplicate()
			if d in ["lianyu", "zhengdao"] and (F31 + range(717, 723) + range(724, 730)).has(id):
				w.append(4486)
			var g := _epics(s, id)
			g.sort()
			w.sort()
			if g != w:
				bad.append([id, g, w])
		_check("epic_troops_" + d, bad.is_empty(), bad.slice(0, 5))
	var z := _state("zhengdao")
	z.map_id = 4
	_check("hall_rechallenge", [466, 467, 468, 469].all(func(t): return _epics(z, t) == [4486]) and _epics(z, 30) == [])
	z.map_id = 148
	_check("first_clear_not", [466, 467, 468, 469].all(func(t): return _epics(z, t) == []))
	_check("summit_flag_not_troop", _epics(z, 30, 35) == [4486] and _epics(z, 125, 36) == [4486] and _epics(z, 30) == [])
	var e := _state("jiusi")
	e.map_id = 4
	_check("hall_low_difficulty_none", _epics(e, 467) == [] and _epics(e, 30, 35) == [])
	# 34～36 层再挑战的标记：开战时取走，只管这一场
	XTianqiSummit._rechallenge = 35
	var a := _logic(z, 30)
	var b := _logic(z, 30)
	_check("summit_mark_one_battle", int(a.get_meta("tianqi_rechallenge", 0)) == 35 and not b.has_meta("tianqi_rechallenge") and XTianqiSummit._rechallenge == 0)
	a.end_battle(1)
	b.end_battle(1)
	# 图鉴：概率按场写，九死看不到洪荒马
	var boss := XDB.rec("Enemies", 860)
	var hi := XMapTransfer.drops(z, boss).filter(func(c): return int(c.kind) == 3 and int(c.id) == 4486)
	_check("book_shows_epic", hi.size() == 1 and absf(float(hi[0].rate) - 0.04) < 1e-9 and not XMapTransfer.drops(e, boss).any(func(c): return int(c.kind) == 3 and int(c.id) == 4486), hi.map(func(c): return c.rate))


# ---- 五 ----
func _mounts() -> void:
	var s := _state("xunchang")
	s.map_id = 148
	var bad := []
	for t in XDB.table("Troops"):
		if not t is Dictionary:
			continue
		XTianqiDrop.store(s).pity["troop:2:4002"] = [10000000, 5]  # 连着没出很多次：在名单里这次必中
		var got := XTianqiDrop.troop_drops(s, int(t.id), 0, 1.0, 1.0, func(): return 0.999).map(func(d): return int(d.id))
		if got != ([4002] if F31.has(int(t.id)) else []):
			bad.append([t.id, got])
	_check("aurora_troops_exact", bad.is_empty(), bad.slice(0, 5))
	XTianqiDrop.store(s).pity.clear()
	for t in [125, 125, 831]:
		XTianqiDrop.troop_drops(s, t, 0, 1.0, 1.0, func(): return 0.999)
	_check("aurora_shared_account", XTianqiDrop.store(s).pity == {"troop:2:4002": [3, 3]}, XTianqiDrop.store(s).pity)
	var rows_: Array = XTianqiDrop.table().v10.signature.troop_rare
	var rates := []
	for b in BONUSES:
		var h := 1.0 + (_new_party(b) - 1.0) * 0.5
		if absf(XTianqiDrop.troop_rare_chance(rows_[0], h) - minf(0.0035, 0.002 * h)) > 1e-12:
			rates.append(b)
	_check("aurora_rates", rows_.size() == 1 and rates.is_empty(), rates)
	var f := _fight("xunchang", 126, 148, true, 0.999, func(st): XTianqiDrop.store(st).pity["troop:2:4002"] = [10000000, 5])
	_check("aurora_in_bag", _count(f[0], "weapon", 4002) == 1 and XTianqiDrop.store(f[0]).pity["troop:2:4002"] == [0, 6], XTianqiDrop.store(f[0]).pity.get("troop:2:4002"))
	f[1].end_battle(0)


# ---- 六 ----
## 启封里会开打的敌群：地图遇敌、地图事件、公共事件里直接写敌群号的战斗；去掉启封下架的事件、教派页、进不去的 224、不遇敌的 158
func _live_troops(s: XState) -> Dictionary:
	var out := {}
	var scan := func(list: Array):
		for c in list:
			if int(c.code) == 301 and int(c.parameters[0]) == 0:
				out[int(c.parameters[1])] = true
	XState.current = s
	for info in XDB.table("MapInfos"):
		if not info is Dictionary or int(info.id) == 224 or not FileAccess.file_exists("res://modes/xiyou/generated/maps/Map%03d.json" % int(info.id)):
			continue
		var m := XDB.map(int(info.id))
		if not XTianqiSummit.no_encounter(s, int(info.id)):
			for x in m.get("encounterList", []):
				out[int(x.troopId)] = true
		for ev in m.get("events", []):
			if not ev is Dictionary or XTianqiTrim.hides(int(info.id), int(ev.id)) or XTianqiSect.hides(int(info.id), int(ev.id)) \
					or XTianqiWeaponRework.hides(int(info.id), int(ev.id)):
				continue
			for pg in ev.pages:
				if not XTianqiSect.page_blocked(s, pg.conditions):
					scan.call(pg.list)
	for ce in XDB.table("CommonEvents"):
		if ce is Dictionary:
			scan.call(ce.list)
	return out


func _sources() -> void:
	var s := _state("zhengdao")
	var live := _live_troops(s)
	var g: Dictionary = XTianqiDrop.table().v10.signature
	# 嘶风逐日驹·洪荒：写死要有来源，而且名单里每个敌群都打得到
	var epic: Dictionary = g.epic.filter(func(r): return int(r.gear[1]) == 4486)[0]
	var dead: Array = (epic.troops as Array).filter(func(t): return not live.has(int(t)))
	for r in g.epic:
		if int(r.gear[1]) in [2011, 4483, 7997, 7998]:
			_check("d492_%d_every_troop_live" % int(r.gear[1]), (r.troops as Array).all(func(t): return live.has(int(t))) and float(r.p) == 0.001, r)
	_check("a4486_has_source", not XTianqiDrop.pool(5).any(func(x): return int(x[1]) == 4486 and int(x[0]) == 3) and (epic.troops as Array).size() == 19 and dead.is_empty(), dead)
	var have := {}
	for gr in 7:
		for f in range(1, 31):
			for list in XTianqiDrop.slot_candidates(f, gr).cands.values():
				for x in list:
					have["%d:%d" % [int(x[0]), int(x[1])]] = true
	for r in (g.epic as Array) + (g.troop_rare as Array):
		if (r.troops as Array).any(func(t): return live.has(int(t))):
			have["%d:%d" % [int(r.gear[0]), int(r.gear[1])]] = true
	for t in live:
		for d in XTianqiDrop._wallet_drops(s, int(t)):   # D568：第 20 层守层者首胜的钱包
			have["%d:%d" % [int(d.kind), int(d.id)]] = true
	var lg := _logic(s)
	var live_enemies := {}
	for t in live:
		for m in XDB.rec("Troops", t).get("members", []):
			live_enemies[int(m.enemyId)] = true
	for e in enemies:
		if live_enemies.has(e.enemy_id):
			for c in lg.drop_chances(e):
				if int(c.kind) >= 2 and float(c.chance) > 0.0:
					have["%d:%d" % [int(c.kind), int(c.id)]] = true
	lg.end_battle(1)
	var none := {}
	var checked := 0
	for r in XTianqiGear.drop_pool():
		var k := "%d:%d" % [int(r[0]), int(r[1])]
		var rec := _rec(int(r[0]), int(r[1]))
		if str(rec.name) == "" or (int(r[0]) == 3 and XTianqiGear.deleted_armor(int(r[1]))) or (int(r[0]) == 2 and XTianqiWeaponRework.retired("weapon", int(r[1]))):
			continue  # 占位数据、启封没有的栏位（掉了换成别的）、撤掉的专武
		checked += 1
		if not have.has(k):
			none[k] = str(rec.name)
	_check("every_gear_has_source", checked > 1700 and none.keys().all(func(k): return NO_SOURCE.has(k)), [checked, none])
	_check("no_source_list_not_stale", NO_SOURCE.keys().all(func(k): return none.has(k)), [NO_SOURCE.keys().filter(func(k): return not none.has(k)), none])
	print("C3_NO_SOURCE ", JSON.stringify(none), " checked=", checked)


# ---- 七 ----
func _snap(s: XState, lg: XBattleLogic) -> Array:
	return [
		enemies.map(func(e): return lg.drop_chances(e).map(func(c): return [int(c.kind), int(c.id), float(c.chance), c.get("fine", false), c.get("sig", "")])),
		enemies.map(func(e): return lg.drop_chances(e, true).map(func(c): return [int(c.kind), int(c.id), float(c.chance)])),
		enemies.map(func(e): return XMapTransfer.drops(s, e.data()).map(func(c): return [int(c.kind), int(c.id), float(c.rate), int(c.fails)])),
	]


func _switch_off() -> void:
	var s := _state("zhengdao", 133.0)
	var lg := _logic(s)
	_set_bonus(s, 133.0)
	var on := _snap(s, lg)
	XTianqiDrop.SIGNATURE_V10 = false
	var off := _snap(s, lg)
	# C2 的算法：留下的行 × signature_base × 倍率；装备行不精细取整
	var m := XTianqiDrop.row_mults(s)
	var want := {}
	for r in rows:
		if XTianqiDrop.keeps_row(s, r[1], r[2], r[3]):
			var k := "%d:%s" % [r[0], r[5]]
			if not want.has(k):
				want[k] = []
			want[k].append([minf(1.0, XTianqiDrop.signature_base(r[1], r[2], r[3], r[0]) * XTianqiDrop.row_mult(m, r[1])), XTianqiDrop.low_item(r[1], r[3], r[2])])
	var bad := []
	var n := 0
	for i in enemies.size():
		for c in off[0][i]:
			var k := "%d:%d:%d" % [enemies[i].enemy_id, c[0], c[1]]
			if want.has(k):
				n += 1
				if not want[k].any(func(w): return absf(w[0] - c[2]) < 1e-12 and w[1] == c[3]):
					bad.append([k, c, want[k]])
	# 剑道首领身上那两行一次性的（D492 保留）：C3 开着、关着同一个数
	var duel := {}
	for part in [on, off]:
		for i in enemies.size():
			for c in part[0][i]:
				if c[0] == 3 and c[1] in [7997, 7998]:
					duel["%d:%d" % [enemies[i].enemy_id, c[1]]] = duel.get("%d:%d" % [enemies[i].enemy_id, c[1]], []) + [c[2]]
	var dm := XTianqiDrop.row_mult(m, 3)
	_check("duel_mounts_kept", duel.size() == 2 and duel.has("2002:7997") and duel.has("2004:7998") and duel["2002:7997"].size() == 2 and duel["2004:7998"].size() == 2
		and duel["2002:7997"].all(func(v): return absf(v - 0.2 / 700.0 * dm) < 1e-9) and duel["2004:7998"].all(func(v): return absf(v - 0.2 / 500.0 * dm) < 1e-9), [duel, dm])
	_check("off_rows_are_c2", n > 4000 and bad.is_empty() and off[0] != on[0], [n, bad.slice(0, 3)])
	_check("off_no_troop_drops", XTianqiDrop.troop_drops(s, 830, 0, 1.0, 1.0, func(): return 0.0).is_empty() and XTianqiDrop.battle_troop_drops(lg).is_empty() and XTianqiDrop.troop_rows(s, 860).is_empty())
	XTianqiDrop.SIGNATURE_V10 = true
	XTianqiDrop.REDESIGN_V10 = false
	_check("redesign_off_too", XTianqiDrop.troop_rows(s, 860).is_empty() and not XTianqiDrop.fine_row(3, 0.01) and not XTianqiDrop.moved_row(s, 3, 4486, 0.001))
	XTianqiDrop.REDESIGN_V10 = true
	_check("switch_back_same", _snap(s, lg) == on)
	lg.end_battle(1)


func _xiyou() -> void:
	XTianqiDrop.table().bonus["tiers"] = _tiers
	var x := XState.new_game_blank()
	XState.current = x
	x.add_actor(1)
	x.actor(1).add_state(45)
	x.actor(1).learn_skill(509)
	x.map_id = 148
	var fx := FixedStream.new()
	fx.by_reason = {"tianqi_epic": 0.0}
	var lg := _logic(x, 830, fx)
	var on := _snap(x, lg)
	_kill_all(lg)
	var r := lg.rewards()
	XTianqiDrop.SIGNATURE_V10 = false
	var off := _snap(x, lg)
	XTianqiDrop.SIGNATURE_V10 = true
	_check("xiyou_rows_same", on == off)
	_check("xiyou_no_epic_draw", not fx.asked.has("tianqi_epic") and not r.drops.any(func(d): return d.get("tq_troop", false)) and not x.flags.has("tianqi"), fx.asked)
	_check("xiyou_old_rows_kept", lg.drop_chances(enemies.filter(func(e): return e.enemy_id == 960)[0]).any(func(c): return int(c.id) == 4536 and int(c.kind) == 3))
	lg.end_battle(1)
