extends Node
## T830-C1 概率底座（掉率重设计 v1.0，XTianqiDrop.REDESIGN_V10／BASE_CURVE_V10）。旧规则在这里另写一遍（_old_*），不借游戏代码当答案：
## 一、新加成曲线、封顶、难度掉落倍率；金钱倍率不跟着变。
## 二、全部敌人的掉落行 × 五档 × 六种加成：2,110 行材料和旧规则逐行相同；249 行只少了托底；装备没有一行比旧的容易，寻常、艰险零加成持平，五档不倒挂。
## 三、真实入口 drop_chances：开、关、荒年都照上面算的；图鉴预览同一套数。
## 四、递增概率精细取整：三档场数、+133%／+206%／+300% 仍在变快；关着时照旧取整。装备行跟着 C3 才用精细取整。
## 五、其它吃全队加成的入口（通用件数、七印、号卷）只降不升。
## 六、开关：REDESIGN_V10、BASE_CURVE_V10 任关一个，全表回旧规则；来回切没有残留。
## 七、西游档：开关怎么拨，掉落行和图鉴一个数都不变，也不多出精细取整标记。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const DIFFS := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]
const BONUSES := [0.0, 75.0, 100.0, 133.0, 206.0, 300.0]
const OLD_DIFF := {"xunchang": 1.0, "jianxian": 1.1, "jiusi": 1.3, "lianyu": 1.5, "zhengdao": 1.8}
const NEW_DIFF := {"xunchang": 1.0, "jianxian": 1.1, "jiusi": 1.18, "lianyu": 1.26, "zhengdao": 1.35}
const OLD_RANGE := {3: [0.03, 0.1], 4: [0.02, 0.06], 5: [0.01, 0.03], 6: [0.005, 0.02]}
## D482（Kyo 12-22）：11 种无其他来源的 ≤0.05% 材料恢复 0.5% 托底
const D482_KEEP := [661, 736, 737, 738, 739, 743, 1766, 1767, 1768, 1769, 1770]

var results: Array = []
var kit: Kit
var rows: Array = []      # [敌人号, 种类, 编号, 原表概率]
var _tiers: Array = []
var enemies: Array = []   # 每种敌人一只，接真实入口用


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
	kit = Kit.new("xiyou_t830_c1_base")
	var old_roll := XEnemy.force_roll
	_tiers = XTianqiDrop.table().bonus.tiers
	XEnemy.force_roll = 100.0  # 神话怪会改西游档掉率，固定成不出
	XTianqiDrop.SIGNATURE_V10 = false  # 这里只核 C1 这一层；C3 的招牌另有 xiyou_t830_c3_signature
	_collect()
	_curve()
	_all_rows()
	_entry()
	_prd()
	_others()
	_switches()
	_xiyou()
	XEnemy.force_roll = old_roll
	XTianqiDrop.SIGNATURE_V10 = true
	XTianqiDrop.table().bonus["tiers"] = _tiers
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _near(a: float, b: float, eps := 0.001) -> bool:
	return absf(a - b) < eps


# ---- 旧规则（v0.8），另写一遍 ----

func _old_party(b: float) -> float:
	return 1.0 + (b * 200.0 / (b + 200.0) if b > 0.0 else b) / 100.0


func _new_party(b: float) -> float:
	return 1.0 + (minf(95.0, b * 155.0 / (b + 155.0)) if b > 0.0 else b) / 100.0


func _old_base(r: Array) -> float:
	var raw := float(r[3])
	if int(r[1]) == 1:
		if raw >= 1.0 and XTianqiDrop.sure_medal(1, int(r[2]), int(r[0])):
			return 1.0
		return minf(1.0, maxf(raw * 0.2, 0.005))
	if raw >= 1.0:
		return 1.0
	if XTianqiDrop.rare_gear(int(r[1]), int(r[2])):
		return raw * 0.2
	var g := XQuality.grade(XDB.rec("Weapons" if int(r[1]) == 2 else "Armors", int(r[2])))
	if not OLD_RANGE.has(g):
		return minf(1.0, maxf(raw * 0.2, 0.005))
	return clampf(raw, OLD_RANGE[g][0], OLD_RANGE[g][1])


func _low_raw(r: Array) -> bool:
	return int(r[1]) == 1 and float(r[3]) <= 0.0005 + 1e-12


func _low(r: Array) -> bool:
	if not _low_raw(r):
		return false
	return not (XTianqiDrop.ITEM_FLOOR_KEEP_V10 and D482_KEEP.has(int(r[2])))


func _new_base(r: Array) -> float:
	if _low(r):
		return float(r[3]) * 0.2
	if int(r[1]) == 3 and float(r[3]) < 1.0 and XTianqiDrop.POOL_AND_SLOT_V10 and XTianqiDrop.REDESIGN_V10 and XTianqiGear.CLEAN_DELETED and XTianqiGear.deleted_armor(int(r[2])):
		return 0.0 if float(r[3]) < 0.003 - 1e-12 else minf(1.0, float(r[3]) * 0.2)
	return _old_base(r)


func _collect() -> void:
	for e in XDB.table("Enemies"):
		if not e is Dictionary or int(e.get("id", 0)) <= 0:
			continue
		enemies.append(XEnemy.new().setup(int(e.id), 1))
		for d in e.get("dropItems", []):
			if int(d.kind) > 0 and float(d.denominator) > 0.0:
				rows.append([int(e.id), int(d.kind), int(d.dataId), 1.0 / float(d.denominator)])
		for x in XBattleLogic._extra_drops(e):
			rows.append([int(e.id), int(x.kind), int(x.id), float(x.rate)])
	var mats := rows.filter(func(r): return int(r[1]) == 1)
	_check("row_counts", mats.size() == 2359 and mats.filter(_low_raw).size() == 249 and mats.filter(_low).size() == 222,
		[mats.size(), mats.filter(_low_raw).size(), mats.filter(_low).size(), rows.size()])


## 出战第一人学寻宝猎人被动（509，没被技能重构定过，走落档表）：把落档表改成一档，全队加成合计就正好是 b。真实来源照常走 party_bonus
func _set_bonus(s: XState, b: float) -> void:
	XTianqiDrop.table().bonus["tiers"] = [[1000, b]]
	if not _near(XTianqiDrop.party_bonus(s), b):
		_check("bonus_knob_%d" % int(b), false, XTianqiDrop.party_bonus(s))


func _state(diff: String, b := 0.0) -> XState:
	var s := Kit.new_game(diff)
	s.battle_members()[0].learn_skill(509)
	_set_bonus(s, b)
	return s


func _logic(s: XState) -> XBattleLogic:
	s.map_id = 5
	var lg := XBattleLogic.new()
	lg.setup(int(XDB.map(5).encounterList[0].troopId), s)
	return lg


func _curve() -> void:
	var want := [[0.0, 0.0], [75.0, 50.543], [100.0, 60.784], [133.0, 71.580], [206.0, 88.449], [245.0, 94.938], [246.0, 95.0], [300.0, 95.0], [1200.0, 95.0]]
	for w in want:
		_check("curve_%d" % int(w[0]), _near(XTianqiDrop.effective(w[0]), w[1]), XTianqiDrop.effective(w[0]))
	_check("curve_negative", XTianqiDrop.effective(-20.0) == -20.0 and XTianqiDrop.effective(-500.0) == -90.0)
	for d in DIFFS:
		var s := _state(d, 133.0)
		_check("diff_%s" % d, XTianqiDrop.drop_diff_mult(s) == NEW_DIFF[d] and XTianqiDrop.difficulty_mult(s) == OLD_DIFF[d] and XTianqiBalance.reward_mult(s) == OLD_DIFF[d],
			[XTianqiDrop.drop_diff_mult(s), XTianqiBalance.reward_mult(s)])
		var m := XTianqiDrop.row_mults(s)
		_check("mults_%s" % d, is_equal_approx(m[0], _old_party(133.0) * OLD_DIFF[d]) and is_equal_approx(m[1], _new_party(133.0) * NEW_DIFF[d]), m)
		_check("mults_split_%s" % d, XTianqiDrop.row_mult(m, 1) == m[0] and XTianqiDrop.row_mult(m, 2) == m[1] and XTianqiDrop.row_mult(m, 3) == m[1])
		_check("pieces_%s" % d, _near(XTianqiDrop.pieces(s, 27), 0.9 * _new_party(133.0) * NEW_DIFF[d], 1e-9), XTianqiDrop.pieces(s, 27))


func _all_rows() -> void:
	var seen := {"same": 0, "low": 0, "gear": 0}
	var bad := {"same": [], "low": [], "easier": [], "slower0": [], "invert": []}
	var base := rows.map(func(r): return XTianqiDrop.signature_base(int(r[1]), int(r[2]), float(r[3]), int(r[0])))
	for b in BONUSES:
		var prev := []
		for d in DIFFS:
			var m := XTianqiDrop.row_mults(_state(d, b))
			for i in rows.size():
				var r: Array = rows[i]
				var p := minf(1.0, float(base[i]) * XTianqiDrop.row_mult(m, int(r[1])))
				var was := minf(1.0, _old_base(r) * _old_party(b) * OLD_DIFF[d])
				if int(r[1]) == 1 and not _low(r):
					seen.same += 1
					if absf(p - was) >= 1e-9:
						bad.same.append([r, d, b, p, was])
				elif _low(r):
					seen.low += 1
					if absf(p - float(r[3]) * 0.2 * _old_party(b) * OLD_DIFF[d]) >= 1e-12 or p >= was:
						bad.low.append([r, d, b, p, was])
				else:
					seen.gear += 1
					if p > was + 1e-12:
						bad.easier.append([r, d, b, p, was])
					var is_del_plug := int(r[1]) == 3 and float(r[3]) < 1.0 and XTianqiDrop.POOL_AND_SLOT_V10 and XTianqiGear.deleted_armor(int(r[2]))
					if not is_del_plug and b == 0.0 and d in ["xunchang", "jianxian"] and absf(p - was) > 1e-12:
						bad.slower0.append([r, d, p, was])
				if d == DIFFS[0]:
					prev.append(p)
				else:
					if p < float(prev[i]) - 1e-12:
						bad.invert.append([r, d, b, p, prev[i]])
					prev[i] = p
	_check("materials_2110_same", seen.same == (2110 + 27) * 30 and bad.same.is_empty(), [seen.same, bad.same.slice(0, 5)])
	_check("materials_249_no_floor", seen.low == 222 * 30 and bad.low.is_empty(), [seen.low, bad.low.slice(0, 5)])
	_check("gear_never_easier", seen.gear > 0 and bad.easier.is_empty(), [seen.gear, bad.easier.size(), bad.easier.slice(0, 5)])
	_check("gear_low_diff_zero_bonus_same", bad.slower0.is_empty(), bad.slower0.slice(0, 5))
	_check("no_difficulty_inversion", bad.invert.is_empty(), [bad.invert.size(), bad.invert.slice(0, 5)])


## 真实入口里每一行的 [键, 概率, 精细标记]；all_rows 连交给通用掉落的也列
func _entry_rows(lg) -> Array:
	var out := []
	for e in enemies:
		for c in lg.drop_chances(e, true):
			out.append(["%d:%d:%d" % [e.enemy_id, int(c.kind), int(c.id)], float(c.chance), bool(c.get("fine", false))])
	return out


func _expect(b: float, d: String, v10: bool, famine := 1.0) -> Dictionary:
	var out := {}
	for r in rows:
		var key := "%d:%d:%d" % [r[0], r[1], r[2]]
		var gear := int(r[1]) >= 2
		var p: float = _new_base(r) if v10 else _old_base(r)
		p *= (_new_party(b) * NEW_DIFF[d] if v10 and gear else _old_party(b) * OLD_DIFF[d]) * famine
		if not out.has(key):
			out[key] = []
		out[key].append([minf(1.0, p), v10 and _low(r)])
	return out


## 入口里每一行都能在期望表里对上；返回 [对上的行数, 对不上的前几行]。火语套装等后加的行不在 Enemies 里，另算
func _compare(got: Array, want: Dictionary) -> Array:
	var ok := 0
	var extra := 0
	var bad := []
	for g in got:
		if not want.has(g[0]):
			extra += 1
		elif (want[g[0]] as Array).any(func(w): return absf(float(w[0]) - float(g[1])) < 1e-9 and bool(w[1]) == bool(g[2])):
			ok += 1
		else:
			bad.append([g, want[g[0]]])
	return [ok, bad.size(), bad.slice(0, 5), extra]


func _entry() -> void:
	for c in [["xunchang", 0.0], ["zhengdao", 133.0], ["jiusi", 300.0]]:
		var s := _state(c[0], c[1])
		var lg := _logic(s)
		_set_bonus(s, c[1])
		var r := _compare(_entry_rows(lg), _expect(c[1], c[0], true))
		_check("entry_%s_%d" % c, r[0] > 5000 and r[1] == 0, r)
		lg.end_battle(1)
	# 荒年：减掉率照旧乘在新公式外面，封顶在乘完之后
	var s2 := _state("zhengdao", 133.0)
	s2.flags.tianqi["line"] = "famine"
	var lg2 := _logic(s2)
	_set_bonus(s2, 133.0)
	lg2.set_meta(XTianqiFamineAlien.META, {})
	var lean := float(XTianqiFamineAlien.data().lean_year.drop_mult)
	var before := XTianqiFamineAlien.drop_mult(lg2)
	XTianqiFamineAlien.fight(lg2)["units"] = {lg2.enemies[0]: {"tier": "qinran"}}
	_check("famine_active", lean < 1.0 and before == 1.0 and XTianqiFamineAlien.drop_mult(lg2) == lean, [lean, before, XTianqiFamineAlien.drop_mult(lg2)])
	var r2 := _compare(_entry_rows(lg2), _expect(133.0, "zhengdao", true, lean))
	_check("entry_famine", r2[0] > 5000 and r2[1] == 0, r2)
	lg2.remove_meta(XTianqiFamineAlien.META)
	lg2.end_battle(1)
	# 招牌关着的老路：材料照旧倍率，装备用新倍率
	var s3 := _state("zhengdao", 133.0)
	var lg3 := _logic(s3)
	_set_bonus(s3, 133.0)
	XTianqiDrop.SIGNATURE = false
	var m3: Array = [0.2 * _old_party(133.0) * OLD_DIFF.zhengdao, 0.2 * _new_party(133.0) * NEW_DIFF.zhengdao]
	var want3 := {}
	for r in rows:
		want3["%d:%d:%d" % [r[0], r[1], r[2]]] = []
	for r in rows:
		want3["%d:%d:%d" % [r[0], r[1], r[2]]].append([float(r[3]) * float(m3[0 if int(r[1]) == 1 else 1]), false])
	var r3 := _compare(_entry_rows(lg3), want3)
	XTianqiDrop.SIGNATURE = true
	_check("entry_signature_off", r3[0] > 5000 and r3[1] == 0, r3)
	lg3.end_battle(1)
	# 图鉴、传送预览：和实战同一套数（预览按 0.001% 取整）
	var s4 := _state("zhengdao", 133.0)
	var want4 := _expect(133.0, "zhengdao", true)
	var bad := []
	var n := 0
	for e in enemies:
		for c in XMapTransfer.drops(s4, e.data()):
			var key := "%d:%d:%d" % [e.enemy_id, int(c.kind), int(c.id)]
			if not want4.has(key):
				continue
			n += 1
			if not (want4[key] as Array).any(func(w): return absf(float(w[0]) * 100.0 - float(c.rate)) <= 0.00051):
				bad.append([key, c.rate, want4[key]])
	_check("preview_same_as_battle", n > 3000 and bad.is_empty(), [n, bad.size(), bad.slice(0, 5)])


## 步长 c 的平均场数（精确累加）
func _mean(p: float, fine := true) -> float:
	var c := XTianqiDrop.prd_step(p, fine)
	var alive := 1.0
	var sum := 0.0
	var n := 1
	while alive > 1e-13 and n < 200000:
		sum += alive
		alive *= 1.0 - minf(1.0, c * n)
		n += 1
	return sum


func _prd() -> void:
	for w in [[0.0015, 666.3], [0.002, 499.7], [0.0025, 399.7]]:
		var m := _mean(w[0])
		_check("prd_mean_%d" % int(w[0] * 100000), absf(m / float(w[1]) - 1.0) < 0.01, m)
		var chain := [0.0, 133.0, 206.0, 300.0].map(func(b): return _mean(w[0] * (1.0 + (_new_party(b) - 1.0) * 0.5)))
		_check("prd_bonus_counts_%d" % int(w[0] * 100000), chain[0] > chain[1] and chain[1] > chain[2] and chain[2] > chain[3], chain)
	_check("prd_coarse_kept", XTianqiDrop.prd_step(0.0015) == XTianqiDrop.prd_step(0.002) and XTianqiDrop.prd_step(0.0015) != XTianqiDrop.prd_step(0.0015, true))
	_check("prd_tiny_no_snap", is_equal_approx(XTianqiDrop.prd_step(0.000014, true), PI * 0.000014 * 0.000014 / 2.0))
	_check("prd_above_5_same", XTianqiDrop.prd_step(0.0734, true) == XTianqiDrop.prd_step(0.0734))
	# 关着时 fine 也不认
	XTianqiDrop.BASE_CURVE_V10 = false
	_check("prd_off", XTianqiDrop.prd_step(0.0015, true) == XTianqiDrop.prd_step(0.0015))
	XTianqiDrop.BASE_CURVE_V10 = true
	# 装备行：C3 关着不用精细取整，实际步长没有一行比旧的大；只开精细取整、不换新区间就会有
	_check("gear_fine_off_without_c3", XTianqiDrop.PRD_FINE_GEAR_V10 and not XTianqiDrop.fine_row(2, 0.01) and XTianqiDrop.fine_row(1, 0.0005) and not XTianqiDrop.fine_row(1, 0.001))
	var off := _gear_steps()
	XTianqiDrop.SIGNATURE_V10 = true
	var fine := XTianqiDrop.fine_row(3, 0.01)
	var on := _gear_steps()
	XTianqiDrop.SIGNATURE_V10 = false
	_check("gear_step_never_easier", off[0] == 0, off)
	_check("gear_fine_would_ease", fine and on[0] > 0, on)
	print("装备行精细取整若现在打开：变容易的行×档×加成 ", on)


## 装备行 × 五档 × 六种加成：实际步长比旧规则大的有多少、最多大多少（按平均概率算）
func _gear_steps() -> Array:
	var n := 0
	var top := 0.0
	var all := 0
	var memo := {}
	for r in rows:
		if int(r[1]) < 2 or float(r[3]) >= 1.0:
			continue
		var b0 := _old_base(r)
		if not memo.has(b0):
			var c := 0
			var t := 0.0
			for d in DIFFS:
				for b in BONUSES:
					var was := XTianqiDrop.prd_step(minf(1.0, b0 * _old_party(b) * OLD_DIFF[d]))
					var now := XTianqiDrop.prd_step(minf(1.0, b0 * _new_party(b) * NEW_DIFF[d]), XTianqiDrop.fine_row(int(r[1]), float(r[3])))
					if now > was + 1e-15:
						c += 1
						t = maxf(t, sqrt(now / was) - 1.0)
			memo[b0] = [c, t]
		n += int(memo[b0][0])
		top = maxf(top, float(memo[b0][1]))
		all += 30
	return [n, all, snappedf(top, 0.0001)]


func _others() -> void:
	for b in BONUSES:
		var s := _state("zhengdao", b)
		var on := [XTianqiDrop.party_mult(s), XTianqiQiyin.drop_mult(s), XTianqiTrumpet.chance(s, 1), XTianqiDrop.pieces(s, 27)]
		XTianqiDrop.BASE_CURVE_V10 = false
		var off := [XTianqiDrop.party_mult(s), XTianqiQiyin.drop_mult(s), XTianqiTrumpet.chance(s, 1), XTianqiDrop.pieces(s, 27)]
		XTianqiDrop.BASE_CURVE_V10 = true
		_check("others_not_easier_%d" % int(b), range(4).all(func(i): return on[i] <= off[i] + 1e-12 and on[i] > 0.0) and on[1] == on[0] and _near(on[0], _new_party(b), 1e-9) and _near(off[0], _old_party(b), 1e-9), [on, off])


func _switches() -> void:
	var s := _state("zhengdao", 133.0)
	var lg := _logic(s)
	_set_bonus(s, 133.0)
	var on1 := _entry_rows(lg)
	var old := _expect(133.0, "zhengdao", false)
	XTianqiDrop.REDESIGN_V10 = false
	var r1 := _compare(_entry_rows(lg), old)
	_check("redesign_off_all_rows_old", r1[0] > 5000 and r1[1] == 0 and not XTianqiDrop.base_curve_on(s), r1)
	_check("redesign_off_mults", XTianqiDrop.drop_diff_mult(s) == 1.8 and _near(XTianqiDrop.effective(133.0), 133.0 * 200.0 / 333.0) and XTianqiDrop.row_mults(s)[0] == XTianqiDrop.row_mults(s)[1])
	XTianqiDrop.REDESIGN_V10 = true
	XTianqiDrop.BASE_CURVE_V10 = false
	XTianqiDrop.POOL_AND_SLOT_V10 = false
	var r2 := _compare(_entry_rows(lg), old)
	_check("base_off_all_rows_old", r2[0] > 5000 and r2[1] == 0, r2)
	XTianqiDrop.BASE_CURVE_V10 = true
	XTianqiDrop.POOL_AND_SLOT_V10 = true
	_check("switch_back_same", _entry_rows(lg) == on1 and XTianqiDrop.base_curve_on(s))
	lg.end_battle(1)


func _xiyou() -> void:
	XTianqiDrop.table().bonus["tiers"] = _tiers
	var x := XState.new_game_blank()
	XState.current = x
	x.add_actor(1)
	x.actor(1).add_state(45)
	x.actor(1).learn_skill(509)
	var lg := _logic(x)
	var snap := func(): return [_entry_rows(lg), enemies.map(func(e): return XMapTransfer.drops(x, e.data()).map(func(c): return [c.kind, c.id, c.rate, c.fails]))]
	var on: Array = snap.call()
	XTianqiDrop.REDESIGN_V10 = false
	var off: Array = snap.call()
	XTianqiDrop.REDESIGN_V10 = true
	XTianqiDrop.SIGNATURE_V10 = true
	var fine: Array = snap.call()
	XTianqiDrop.SIGNATURE_V10 = false
	_check("xiyou_rows_same", (on[0] as Array).size() > 5000 and on == off and on == fine, (on[0] as Array).size())
	_check("xiyou_no_flag", (on[0] as Array).all(func(r): return not r[2]) and not XTianqiDrop.base_curve_on(x))
	# 照原版式子：原表概率 × 这只怪的掉落率
	var want := {}
	for r in rows:
		var key := "%d:%d:%d" % [r[0], r[1], r[2]]
		if not want.has(key):
			want[key] = []
		want[key].append(float(r[3]))
	var rate := {}
	for e in enemies:
		rate[e.enemy_id] = XAlienBattle.drop_item_rate(x, e)
	# 不在 Enemies 表里的行（别的模块补进来的，如 584／601 身上的 3501、3502）上面 on＝off 已经管住，这里只核表里的
	var bad := (on[0] as Array).filter(func(g): return want.has(g[0]) and not (want[g[0]] as Array).any(func(w): return absf(float(w) * float(rate[int(str(g[0]).split(":")[0])]) - float(g[1])) < 1e-9))
	_check("xiyou_rows_original_formula", bad.is_empty(), [bad.size(), bad.slice(0, 5)])
	_check("xiyou_mults_one", XTianqiBalance.reward_mult(x) == 1.0 and XTianqiDrop.drop_diff_mult(x) == 1.0)
	lg.end_battle(1)
