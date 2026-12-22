extends Node
## T835（掉率重设计 v1.0 卡 4）：破印兵器四入口重标、20 次保底、28～30 层守层者首杀必给。
## 一、四个入口认得对，五档 × 六种加成的概率等于方案 4.1，高难不比低难难出，堆满到不了 100%；荒年先乘再夹硬顶
## 二、连空 19 次第 20 次必出；四个入口各记各的，换入口不清零；31 层和牢妲 30 层共用
## 三、首杀必给一把当层方向的破印阶，每层一次（替身同层）；T466 领过后走 31 层强敌档；旧档已过的层算领过
## 四、真存盘再读：计数、已领层号不丢，读档重打结果一样；旧档缺字段不报错
## 五、开关关掉（DROP_V10、REDESIGN_V10 各一次）回到旧规则；西游档零改动
## 长跑模拟在 xiyou_t830_c4_sim.gd。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const C4 := preload("res://tests/lib/breaker_c4_kit.gd")
const B := preload("res://modes/xiyou/core/tianqi_breaker_weapons.gd")
const HOME := {28: 145, 29: 144, 30: 146}  # 正式守层者所在的图；4 是大厅（牢妲再挑战）
const BONUSES := [0.0, 75.0, 133.0, 206.0, 300.0, 1200.0]

var results: Array = []
var kit: Kit
var _tiers: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	kit = Kit.new("xiyou_t830_c4_breaker")
	_tiers = XTianqiDrop.table().bonus.tiers
	_rates()
	_pity()
	_guardian_first()
	_laoda_early()
	_real_grant()
	_save()
	_switch_off()
	_xiyou_untouched()
	B.drop_roll_tape = []
	XTianqiDrop.table().bonus["tiers"] = _tiers
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 用给定的掷数打赢一场，返回掉的破印兵器
func _win(lg, first := 0.999999) -> Array:
	B.drop_roll_tape = [first, 0.0, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5]
	var got := B.grant_battle(lg)
	B.drop_roll_tape = []
	return got.filter(func(x): return x.type == "weapon")


func _acct(s: XState, entry: String) -> Array:
	var row = XTianqiDrop.store(s).breaker_pity.get(entry)
	return [int(row[0]), int(row[1])] if row is Array else []


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 1e-9


func _rates() -> void:
	var bad := []
	var steps := []
	var upside := []
	var top := 0.0
	for di in 5:
		var s := C4.state(C4.DIFFS[di])
		for entry in C4.ENTRIES:
			var lg := C4.entry_logic(s, entry)
			var sp := B.drop_spec(lg)
			if str(sp.get("entry", "")) != entry or B.v10_entry(s, sp, int(lg.troop_id)) != entry:
				bad.append(["entry", entry, sp])
				continue
			for b in BONUSES:
				C4.set_bonus(b)
				var p := C4.plan_rate(entry, di, b)
				var got := B.v10_rate(s, entry, XTianqiDrop.party_mult(s, XTianqiDrop._members(lg)))
				top = maxf(top, got)
				if not _near(got, p):
					bad.append([entry, di, b, got, p])
				if di > 0 and p < C4.plan_rate(entry, di - 1, b) - 1e-12:
					upside.append([entry, di, b])
				# 真结算走的就是这个概率：没空过时，掷数压在第一次几率两侧，一中一不中
				var c := XTianqiDrop.prd_step(p)
				XTianqiDrop.store(s).breaker_pity.clear()
				var hit := _win(lg, c - 1e-6).size()
				XTianqiDrop.store(s).breaker_pity.clear()
				var miss := _win(lg, c + 1e-6).size()
				if hit != 1 or miss != 0:
					steps.append([entry, di, b, hit, miss])
			lg.set_meta(XTianqiFamineAlien.META, {"units": {1: 1}})
			var fm := XTianqiFamineAlien.drop_mult(lg)
			for b in [0.0, 1200.0]:
				C4.set_bonus(b)
				var p2 := minf(float(C4.CAP[entry][di]), float(C4.RATE[entry][di]) * C4.party(b) * fm)
				XTianqiDrop.store(s).breaker_pity.clear()
				var h := _win(lg, XTianqiDrop.prd_step(p2) - 1e-6).size()
				XTianqiDrop.store(s).breaker_pity.clear()
				var m := _win(lg, XTianqiDrop.prd_step(p2) + 1e-6).size()
				if fm >= 1.0 or h != 1 or m != 0:
					steps.append(["famine", entry, di, b, fm, h, m])
			lg.remove_meta(XTianqiFamineAlien.META)
	_check("rates_match_plan", bad.is_empty(), bad.slice(0, 5))
	_check("grant_uses_rate", steps.is_empty(), steps.slice(0, 5))
	_check("harder_not_rarer", upside.is_empty(), upside)
	_check("never_sure", _near(top, 0.70), top)


func _pity() -> void:
	var s := C4.state("zhengdao", 0.0)
	# 交替打四个入口，每次都掷最差的数：各自都在 20 场内出（递增概率先涨满，所以比 20 早；硬保底下面单独验）
	var first := {}
	for n in range(1, 21):
		for entry in C4.ENTRIES:
			C4.set_bonus(0.0)
			if _win(C4.entry_logic(s, entry)).size() == 1 and not first.has(entry):  # 每次重新开场：所在地图决定入口
				first[entry] = n
	_check("each_entry_within_20", first.size() == 4 and first.values().all(func(v): return int(v) <= 20 and int(v) > 1), first)
	# 硬保底：概率压到 5%，递增 20 次也远没满，第 20 次照样出
	for entry in C4.ENTRIES:
		XTianqiDrop.store(s).breaker_pity.clear()
		var hits := []
		for n in range(1, 41):
			if B.v10_roll(s, entry, _low_roll(0.05)):
				hits.append(n)
			B.drop_roll_tape = []
		_check("hard_20_" + entry, hits == [20, 40] and _acct(s, entry) == [0, 40], [hits, _acct(s, entry)])
	XTianqiDrop.store(s).breaker_pity.clear()
	for i in 7:
		B.v10_roll(s, "abyss_elite", _low_roll(0.05))
	for i in 3:
		B.v10_roll(s, "trial_boss", _low_roll(0.05))
	B.drop_roll_tape = []
	_check("entries_separate", _acct(s, "abyss_elite") == [7, 7] and _acct(s, "trial_boss") == [3, 3] and _acct(s, "f31").is_empty(), XTianqiDrop.store(s).breaker_pity)
	_check("pity_apart_from_signature", XTianqiDrop.store(s).pity.is_empty(), XTianqiDrop.store(s).pity)


## 放一个最差的掷数，返回概率 p
func _low_roll(p: float) -> float:
	B.drop_roll_tape = [0.999999]
	return p


func _guardian_first() -> void:
	var dirs := {28: [1, 2], 29: [3, 4], 30: [5, 6]}
	for row in [[464, 28], [465, 29], [466, 30], [763, 28], [764, 29], [765, 30], [812, 28], [813, 29], [814, 30]]:
		for diff in ["xunchang", "zhengdao"]:
			var s := C4.state(diff)
			var fl := int(row[1])
			s.set_variable(20, fl)
			var lg := C4.logic(s, HOME[fl], int(row[0]))
			var one := _win(lg)
			var item: Dictionary = one[0].item if one.size() == 1 else {}
			var ok: bool = one.size() == 1 and B.stage_of(item) == "seal" and dirs[fl].has(int(B.weapon(str(item.breaker.key)).direction))
			var acct := XTianqiDrop.store(s)
			_check("first_sure_t%d_%s" % [row[0], diff], ok and acct.breaker_guardian_got == [fl] and acct.breaker_pity.is_empty(), [one, acct])
			# 再打：不再必给，T466 走 31 层强敌档，其余走深渊精英
			var again := _win(lg)
			var want := "f31" if int(row[0]) == 466 else "abyss_elite"
			_check("again_t%d_%s" % [row[0], diff], again.is_empty() and _acct(s, want) == [1, 1] and acct.breaker_pity.size() == 1 and acct.breaker_guardian_got == [fl], acct)
	# 同一层正身、替身只给一次
	var s2 := C4.state("jiusi")
	s2.set_variable(20, 30)
	var a := _win(C4.logic(s2, HOME[30], 765)).size()
	var b := _win(C4.logic(s2, 4, 466)).size()
	_check("stand_in_shares_floor", a == 1 and b == 0 and _acct(s2, "f31") == [1, 1], [a, b])
	# 牢妲 30 层和 31 层强敌共用一个计数
	_win(C4.logic(s2, 148, 125))
	_check("laoda_shares_f31", _acct(s2, "f31") == [2, 2], XTianqiDrop.store(s2).breaker_pity)
	# 旧档：没有记录但已经过了这一层
	var s3 := C4.state("jiusi")
	s3.set_variable(20, 31)
	_check("old_passed_30", _win(C4.logic(s3, 4, 466)).is_empty() and _acct(s3, "f31") == [1, 1] and XTianqiDrop.store(s3).breaker_guardian_got.is_empty())
	s3.set_variable(20, 29)
	_check("old_passed_28_not_29", _win(C4.logic(s3, HOME[28], 464)).is_empty() and _win(C4.logic(s3, HOME[29], 465)).size() == 1)
	# 荒年不影响首杀必给
	s3.set_variable(20, 30)
	var lf := C4.logic(s3, HOME[30], 466)
	lf.set_meta(XTianqiFamineAlien.META, {"units": {1: 1}})
	_check("first_sure_in_famine", _win(lf).size() == 1)


## 没到 30 层先在大厅牢妲打赢 30 层守层者：只按 31 层强敌档掷，不动首杀；正式打通 30 层（本体、两个替身）仍必给一把
func _laoda_early() -> void:
	for troop in [466, 765, 814]:
		var s := C4.state("jiusi")
		s.set_variable(20, 25)
		var hall := C4.logic(s, 4, 466)
		var miss := _win(hall).size()
		var hit := _win(hall, 0.0).size()  # 掷中也只是普通掉落，不记首杀
		var acct := XTianqiDrop.store(s)
		_check("laoda_early_f31_t%d" % troop, miss == 0 and hit == 1 and _acct(s, "f31") == [0, 2] and acct.breaker_pity.size() == 1 and acct.breaker_guardian_got.is_empty(), [miss, hit, acct])
		s.set_variable(20, 30)
		var first := _win(C4.logic(s, HOME[30], troop))
		_check("laoda_early_then_first_t%d" % troop, first.size() == 1 and B.stage_of(first[0].item) == "seal" and acct.breaker_guardian_got == [30] and _acct(s, "f31") == [0, 2], [first.size(), acct])
		# 领过之后牢妲照旧 31 层强敌档
		_check("laoda_after_first_t%d" % troop, _win(C4.logic(s, 4, 466)).is_empty() and _acct(s, "f31") == [1, 3], acct)


## 走整套结算 rewards → grant（不只调 grant_battle）
func _real_grant() -> void:
	var s := C4.state("zhengdao")
	s.set_variable(20, 30)
	var n := func(): return s.gear.filter(func(g): return B.stage_of(g) == "seal").size()
	var lg := C4.logic(s, HOME[30], 466)
	for e in lg.enemies:
		e.hp = 0
	var before: int = n.call()
	lg.grant(lg.rewards())
	_check("full_settle_first_kill", n.call() == before + 1 and XTianqiDrop.store(s).breaker_guardian_got == [30], [before, n.call()])


func _save() -> void:
	var s := C4.state("lianyu")
	s.set_variable(20, 30)
	_win(C4.logic(s, HOME[30], 466))
	XTianqiDrop.store(s).breaker_pity["f31"] = [19, 40]
	XTianqiDrop.store(s).breaker_pity["trial_elite"] = [4, 9]
	var b := kit.roundtrip()
	_check("roundtrip", b != null and _acct(b, "f31") == [19, 40] and _acct(b, "trial_elite") == [4, 9] and B.guardian_claimed(b, 30) and not B.guardian_claimed(b, 31), b.flags.tianqi.drop if b else null)
	C4.set_bonus(0.0)
	_check("pity_after_load", _win(C4.logic(b, 4, 466)).size() == 1 and _acct(b, "f31") == [0, 41], b.flags.tianqi.drop.breaker_pity)
	# 读档重打：不塞掷数，同一个档连打 12 场的中与不中逐场一样
	var play := func(st: XState) -> Array:
		var lg := C4.entry_logic(st, "abyss_elite")
		var out := []
		for i in 12:
			out.append(B.grant_battle(lg).any(func(x): return x.type == "weapon"))
		return out
	XState.current = b
	kit.save()
	var one: Array = play.call(kit.reload())
	var two: Array = play.call(kit.reload())
	_check("reload_same_result", one == two and one.has(true) and one.has(false), [one, two])
	# 旧档：掉落账在、没有这两个字段；和整个掉落账都没有
	XState.current = b
	kit.save()
	kit.edit_raw(func(d):
		_drop_of(d).erase("breaker_pity")
		_drop_of(d).erase("breaker_guardian_got"))
	var o := kit.reload()
	_check("old_no_fields", o != null and not o.flags.tianqi.drop.has("breaker_pity") and not B.guardian_claimed(o, 30))
	o.set_variable(20, 31)
	_check("old_no_fields_play", _win(C4.logic(o, 4, 466)).is_empty() and _acct(o, "f31") == [1, 1])
	kit.save()
	kit.legacy(["drop"])
	var o2 := kit.reload()
	_check("old_no_section", o2 != null and B.guardian_claimed(o2, 30) and _win(C4.logic(o2, 148, 125)).is_empty() and _acct(o2, "f31") == [1, 1])


func _drop_of(d: Dictionary) -> Dictionary:
	return _find(d, "tianqi").drop


func _find(d: Dictionary, key: String) -> Dictionary:
	if d.get(key) is Dictionary:
		return d[key]
	for k in d:
		if d[k] is Dictionary:
			var r := _find(d[k], key)
			if not r.is_empty():
				return r
	return {}


## 旧规则：基础率 × 全队 × 难度倍率，一次一掷、不记账、守层者 35% 可反复
func _switch_off() -> void:
	for sw in ["DROP_V10", "REDESIGN_V10"]:
		if sw == "DROP_V10":
			B.DROP_V10 = false
		else:
			XTianqiDrop.REDESIGN_V10 = false
		var bad := []
		for di in 5:
			var s := C4.state(C4.DIFFS[di])
			s.set_variable(20, 30)
			for entry in C4.ENTRIES + ["guardian"]:
				var lg := C4.logic(s, 4, 466) if entry == "guardian" else C4.entry_logic(s, entry)
				for b in [0.0, 133.0, 1200.0]:
					C4.set_bonus(b)
					var pm: float = C4.party(b) if sw == "DROP_V10" else 1.0 + b * 200.0 / (b + 200.0) / 100.0
					var p := minf(1.0, float(C4.OLD_RATE[entry]) * pm * float(C4.OLD_DIFF[di]))
					var hit := _win(lg, p - 1e-9).size()
					var miss := _win(lg, p + 1e-9).size() if p < 1.0 else 0
					if hit != 1 or miss != 0:
						bad.append([entry, di, b, p, hit, miss])
			var acct = XTianqiSave.peek(s, "drop")
			if acct is Dictionary and not (acct.get("breaker_pity", {}).is_empty() and acct.get("breaker_guardian_got", []).is_empty()):
				bad.append(["acct", acct])
		_check("off_%s_old_rule" % sw, bad.is_empty() and not B.drop_v10_on(XState.current), bad.slice(0, 5))
		B.DROP_V10 = true
		XTianqiDrop.REDESIGN_V10 = true


func _xiyou_untouched() -> void:
	var x := XState.new_game_blank()
	XState.current = x
	x.add_actor(1)
	x.set_variable(20, 30)
	var flags := var_to_str(x.flags)
	var bad := []
	for on in [true, false]:
		B.DROP_V10 = on
		for row in [[4, 466], [148, 125], [C4.layer_map(28), 2], [C4.layer_map(24), 2]]:
			var lg := C4.logic(x, int(row[0]), int(row[1]))
			var gear := x.gear.size()
			B.drop_roll_tape = [0.0, 0.0]
			if not B.grant_battle(lg).is_empty() or x.gear.size() != gear or B.drop_roll_tape.size() != 2 or B.drop_v10_on(x):
				bad.append([on, row])
	B.DROP_V10 = true
	B.drop_roll_tape = []
	_check("xiyou_zero", bad.is_empty() and var_to_str(x.flags) == flags, bad)
