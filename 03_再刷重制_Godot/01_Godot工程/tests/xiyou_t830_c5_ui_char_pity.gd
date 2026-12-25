extends Node
## T830-C5：状态页显示、启封独立特效分档、按档位权重抽角色（D467）、进阶石／命座石保底、副本首领附加。
## 一、开局 5 人：3 个种子各抽一批，和解析值比（至少 1 个超强者 九死 47%、炼狱 63%、证道 75%）；关开关和旧算法逐次相同。
## 二、通关抽：只有第 20 层的混合抽按权重；其余各次和旧算法相同；读档候选不变。
## 三、保底：解析算平均场数、P99；3 个种子模拟对照；第 75／88／125 场必出；角色不在队、已拿够不计数；旧档没有这一项照样能用。
## 四、真公共事件 1439：五档抽奖券、天顶剑不出、命座石第 88 场必出；关开关和西游档拿到的就是原指令。
## 五、状态页启封／西游分流。六、特效分档启封／西游分流。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const DIFFS := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]
const WEIGHTS := {"xunchang": [0.60, 0.40, 0.0], "jianxian": [0.52, 0.48, 0.0], "jiusi": [0.46, 0.42, 0.12], "lianyu": [0.38, 0.44, 0.18], "zhengdao": [0.30, 0.46, 0.24]}
const PLAN_GE1 := {"xunchang": 0.0, "jianxian": 0.0, "jiusi": 0.47, "lianyu": 0.63, "zhengdao": 0.75}
const TICKETS := {"xunchang": 6, "jianxian": 8, "jiusi": 10, "lianyu": 12, "zhengdao": 15}
## 道具 → [角色, 几分之一, 第几场必出, 方案平均, 方案 P99]
const STONES := {2903: [168, 30, 75, 29.6, 71], 2894: [107, 35, 88, 34.6, 83], 2895: [120, 35, 88, 34.6, 83],
	2935: [171, 50, 125, 49.6, 119], 2937: [172, 50, 125, 49.6, 119], 2944: [175, 50, 125, 49.6, 119]}
const ROLLS := 3000

var results: Array = []
var kit: Kit


class Host:
	extends "res://tests/xiyou_event_compare.gd".EventHost
	var toasts: Array = []

	func toast(t) -> void:
		toasts.append(str(t))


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
	GameApp.fast_headless_frames()
	kit = Kit.new("xiyou_t830_c5")
	var t0 := Time.get_ticks_msec()
	for fn in [_lineups, _draws, _pity_math, _pity_rules, _pity_entries, _boss_event, _status, _fx]:
		await fn.call()
		print("TIME ", fn.get_method(), " ", Time.get_ticks_msec() - t0)
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _rng(sd: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	return r


# ---- 一、开局 ----

## 旧算法另写一遍（按人头均匀）
func _old_lineup(key: String, rng: RandomNumberGenerator) -> Array:
	var p := XTianqi.pool(key)
	var rest: Array = p[XTier.WEAK] + p[XTier.STRONG] + p[XTier.SUPER]
	XTianqi._shuffle(rest, rng)
	var out := []
	var supers := 0
	for id in rest:
		if out.size() >= 5:
			break
		if XTianqiSkills.is_super(id, true):
			if supers >= XTianqi.lineup_super_max(key):
				continue
			supers += 1
		out.append(id)
	XTianqi._shuffle(out, rng)
	XTianqi._seat_lineup(out, int(XTianqi.difficulty(key).super_cap), XTianqi.helper_super_key(key), rng)
	return out


func _lineups() -> void:
	for key in DIFFS:
		var w: Array = WEIGHTS[key]
		var cap := XTianqi.lineup_super_max(key)
		# 解析：逐格推「已有几个超强者」的分布
		var dist := {0: 1.0}
		for i in 5:
			var nx := {}
			for n in dist:
				var pu := float(w[2]) if n < cap else 0.0
				nx[n] = float(nx.get(n, 0.0)) + dist[n] * (1.0 - pu)
				if pu > 0.0:
					nx[n + 1] = float(nx.get(n + 1, 0.0)) + dist[n] * pu
			dist = nx
		var want1 := 1.0 - float(dist[0])
		_check("lineup_plan_%s" % key, absf(want1 - float(PLAN_GE1[key])) < 0.006, want1)
		var per_seed := []
		var seen := {}
		var weak := 0
		var strong := 0
		var p := XTianqi.pool(key)
		var tier_of := {}
		for tier in p:
			for id in p[tier]:
				tier_of[id] = tier
		# 大样本直接调抽人那一步（候选池只建一次）；真入口 roll_lineup 另跑一小批，核合法、和这一步抽出同样的 5 个人
		for sd in Kit.SEEDS:
			var rng := _rng(sd)
			var ge1 := 0
			for i in ROLLS:
				var l := XTianqi._weighted_lineup(p, XTianqi.LINEUP_WEIGHTS[key], cap, rng)
				var n := {XTier.WEAK: 0, XTier.STRONG: 0, XTier.SUPER: 0}
				for id in l:
					seen[id] = true
					n[tier_of[id]] += 1
				weak += n[XTier.WEAK]
				strong += n[XTier.STRONG]
				ge1 += 1 if n[XTier.SUPER] > 0 else 0
			per_seed.append(snappedf(float(ge1) / ROLLS, 0.0001))
		var bad := []
		for i in 60:
			var l := XTianqi.roll_lineup(key, _rng(i))
			var same := XTianqi._weighted_lineup(p, XTianqi.LINEUP_WEIGHTS[key], cap, _rng(i))
			var a0 := l.duplicate()
			a0.sort()
			same.sort()
			if a0 != same or not XTianqi.lineup_ok(key, l):
				bad.append(l)
		print("LINEUP ", key, " 解析 ", snappedf(want1, 0.0001), " 三种子 ", per_seed)
		_check("lineup_mc_%s" % key, per_seed.all(func(v): return absf(v - want1) < 0.03), [want1, per_seed])
		_check("lineup_ok_%s" % key, bad.is_empty(), bad.slice(0, 3))
		var ws := float(weak) / float(weak + strong)
		_check("lineup_weak_share_%s" % key, absf(ws - float(w[0]) / (float(w[0]) + float(w[1]))) < 0.02, ws)
		_check("lineup_everyone_seen_%s" % key, seen.size() == tier_of.size(), [seen.size(), tier_of.size()])
		for sw in ["CHAR", "MASTER"]:
			_set_switch(sw, false)
			var a := _rng(5)
			var b := _rng(5)
			_check("lineup_off_%s_%s" % [sw, key], range(20).all(func(_i): return XTianqi.roll_lineup(key, a) == _old_lineup(key, b)))
			_set_switch(sw, true)


func _set_switch(which: String, on: bool) -> void:
	match which:
		"CHAR": XTianqi.CHAR_WEIGHTED_V10 = on
		"STONE": XTianqiDrop.STONE_PITY_V10 = on
		"BOSS": XTianqiDrop.BOSS_EXTRA_V10 = on
		"STATUS": XStatusPage.STATUS_SHOW_TQ = on
		"FX": XDropFx.TIANQI_SEPARATE_RULES = on
		"MASTER": XTianqiDrop.REDESIGN_V10 = on


# ---- 二、通关抽 ----

func _old_offer(s: XState, n: int, rng: RandomNumberGenerator) -> Array:
	var r := XTianqi.draw_rule(s, n)
	var pool := XTianqi.draw_pool(s, r.tiers)
	XTianqi._shuffle(pool, rng)
	return pool.slice(0, int(r.count))


func _offer_at(s: XState, n: int, rng: RandomNumberGenerator) -> Array:
	s.flags.tianqi["draws"] = n
	s.flags.tianqi.erase("offer")
	return XTianqi.draw_offer(s, rng)


func _draws() -> void:
	var want := {"xunchang": 0.45, "jiusi": 1.0 - pow(0.65, 3), "lianyu": 1.0 - pow(0.65, 5)}
	for key in DIFFS:
		var s := Kit.new_game(key)
		var bad := []
		for n in XTianqi.DRAW_MAX:
			var r := XTianqi.draw_rule(s, n)
			if int(r.count) <= 0 or (n == 3 and want.has(key)):
				continue
			if range(6).any(func(i): return _offer_at(s, n, _rng(i)) != _old_offer(s, n, _rng(i))):
				bad.append(n)
		_check("draw_others_same_%s" % key, bad.is_empty(), bad)
		if not want.has(key):
			continue
		var top: String = XTier.STRONG if key == "xunchang" else XTier.SUPER
		var tops := XTianqi.draw_pool(s, [top])
		var r3 := XTianqi.draw_rule(s, 3)
		var count := int(r3.count)
		var pools := {}
		for tier in r3.tiers:
			pools[tier] = XTianqi.draw_pool(s, [tier])
		var per_seed := []
		var dup := 0
		for sd in Kit.SEEDS:
			var rng := _rng(sd)
			var hit := 0
			for i in 60:  # 真入口：不重复、个数对
				var o := _offer_at(s, 3, rng)
				var uniq := {}
				for id in o:
					uniq[id] = true
				dup += 1 if uniq.size() != count else 0
			for i in 6000:
				var by := {}
				for tier in r3.tiers:
					by[tier] = pools[tier].duplicate()
				var got := false
				for k in count:
					got = tops.has(XTianqi._weighted_take(by, XTianqi.mix_weights(3, r3.tiers), rng)) or got
				hit += 1 if got else 0
			per_seed.append(snappedf(hit / 6000.0, 0.0001))
		print("DRAW20 ", key, " 解析 ", snappedf(want[key], 0.0001), " 三种子 ", per_seed)
		_check("draw20_%s" % key, dup == 0 and per_seed.all(func(v): return absf(v - float(want[key])) < 0.025), [want[key], per_seed, dup])
		for sw in ["CHAR", "MASTER"]:
			_set_switch(sw, false)
			_check("draw20_off_%s_%s" % [sw, key], range(10).all(func(i): return _offer_at(s, 3, _rng(i)) == _old_offer(s, 3, _rng(i))))
			_set_switch(sw, true)
	var s2 := Kit.new_game("lianyu", "war", 4242)
	s2.set_variable(20, 21)
	s2.flags.tianqi["draws"] = 3
	_check("draw20_reload_same", kit.reload_same(func(st): return XTianqi.draw_offer(st)))


# ---- 三、保底 ----

## 逐场推：返回 [平均场数, P99]
func _exact(id: int) -> Array:
	var alive := 1.0
	var mean := 0.0
	var p99 := 0
	for n in range(1, int(STONES[id][2]) + 1):
		var c := XTianqiDrop.stone_chance(id, n - 1)
		mean += n * alive * c
		alive *= 1.0 - c
		if p99 == 0 and alive <= 0.01:
			p99 = n
	return [mean, p99, alive]


func _pity_math() -> void:
	for id in STONES:
		var row: Array = STONES[id]
		var e := _exact(id)
		_check("pity_mean_%d" % id, absf(e[0] - float(row[3])) < 0.6 and e[2] == 0.0, e)
		_check("pity_p99_%d" % id, absi(int(e[1]) - int(row[4])) <= 3, e)
		_check("pity_cap_%d" % id, XTianqiDrop.stone_chance(id, int(row[2]) - 1) == 1.0 and XTianqiDrop.stone_chance(id, int(row[2]) - 2) < 1.0)
		var means := []
		var longest := 0
		for sd in Kit.SEEDS:
			var s := _with(int(row[0]), "jianxian")
			XTianqiDrop.store(s)["seed"] = sd
			var got := 0
			var gap := 0
			var n := 0
			while got < 600:
				n += 1
				gap += 1
				if XTianqiDrop.roll_stone(s, id):
					got += 1
					longest = maxi(longest, gap)
					gap = 0
			means.append(snappedf(n / 600.0, 0.01))
		print("STONE ", id, " 解析 平均 ", snappedf(e[0], 0.01), " P99 ", e[1], " 三种子平均 ", means, " 最长 ", longest)
		_check("pity_mc_%d" % id, means.all(func(v): return absf(v / e[0] - 1.0) < 0.08) and longest <= int(row[2]), [e, means, longest])


## 启封新局，把角色 id 放进队里
func _with(actor: int, diff := "jianxian") -> XState:
	var s := Kit.new_game(diff)
	if not s.party.has(actor):
		XTianqi._joining = true
		s.add_actor(actor)
		XTianqi._joining = false
	return s


func _set_fails(s: XState, id: int, n: int) -> void:
	XTianqiDrop.store(s)["stone_pity"] = {str(id): [n, n]}


func _pity_rules() -> void:
	for id in STONES:
		var actor := int(STONES[id][0])
		var s := _with(actor)
		_check("in_party_%d" % id, s.party.has(actor) and XTianqiDrop.stone_counts(s, id), s.party)
		var need := int(XTianqiDrop.STONES[id].max)
		s.gain_item(id, need)
		_check("enough_no_count_%d" % id, not XTianqiDrop.stone_counts(s, id), s.item_count(id))
		s.gain_item(id, -1)
		_check("one_short_counts_%d" % id, XTianqiDrop.stone_counts(s, id))
		s.actor_advance[actor] = need
		_check("maxed_no_count_%d" % id, not XTianqiDrop.stone_counts(s, id))
		_check("absent_no_count_%d" % id, not XTianqiDrop.stone_counts(Kit.new_game(), id))
		# 每阶一颗、满几阶：和进阶表一致
		var rows := XAdvance.rows().filter(func(r): return int(r.actor) == actor and r.items.any(func(p): return int(p[0]) == id))
		_check("advance_table_%d" % id, rows.size() == need, [rows.size(), need])
	# 旧档没有这一项；存读之后计数在；读档重掷结果不变
	var s2 := _with(171)
	XTianqiDrop.store(s2)
	kit.save()
	kit.legacy(["drop/stone_pity"])
	var back := kit.reload()
	_check("legacy_fails_zero", XTianqiDrop.stone_fails(back, 2935) == 0)
	XTianqiDrop.roll_stone(back, 2935)
	_set_fails(back, 2935, 57)
	var again := kit.roundtrip()
	_check("saved_count", XTianqiDrop.stone_fails(again, 2935) == 57, XTianqiDrop.stone_fails(again, 2935))
	_check("reload_same", kit.reload_same(func(st): return range(80).map(func(_i): return XTianqiDrop.roll_stone(st, 2935))))


func _logic(s: XState, map_id: int) -> XBattleLogic:
	s.map_id = map_id
	var lg := XBattleLogic.new()
	lg.setup(3, s)
	return lg


func _pity_entries() -> void:
	# 甚尔、宿傩：第 125 场必出，第 124 场空了会记到 124
	for who in [XDungeon.TOJI, XDungeon.SUKUNA]:
		var id := int(who.stone)
		var s := _with(int(who.actor))
		_set_fails(s, id, 124)
		var text := XDungeon.roll_advance_stone(s, who)
		_check("entry_125_%d" % id, text != "" and s.item_count(id) == 1 and XTianqiDrop.stone_fails(s, id) == 0, text)
		var s2 := _with(int(who.actor))
		var n := 0
		while s2.item_count(id) == 0 and n < 200:
			XDungeon.roll_advance_stone(s2, who)
			n += 1
		_check("entry_within_%d" % id, n <= 125, n)
		# 不在队：照原版独立掷，计数不动
		var s3 := Kit.new_game()
		_set_fails(s3, id, 124)
		MVInterpreter.fixed_random = 0.5
		_check("entry_absent_%d" % id, XDungeon.roll_advance_stone(s3, who) == "" and XTianqiDrop.stone_fails(s3, id) == 124)
		MVInterpreter.fixed_random = 0.0
		_check("entry_absent_old_%d" % id, XDungeon.roll_advance_stone(s3, who) != "" and XTianqiDrop.stone_fails(s3, id) == 124)
		# 关开关：在队也照原版
		for sw in ["STONE", "MASTER"]:
			var s4 := _with(int(who.actor))
			_set_fails(s4, id, 124)
			_set_switch(sw, false)
			MVInterpreter.fixed_random = 0.5
			_check("entry_off_%s_%d" % [sw, id], XDungeon.roll_advance_stone(s4, who) == "" and XTianqiDrop.stone_fails(s4, id) == 124)
			_set_switch(sw, true)
		MVInterpreter.fixed_random = -1.0
	# 谷雨：真入口 roll_stone
	var g := _with(175)
	_set_fails(g, 2944, 124)
	_check("guyu_125", XGuyu.roll_stone(_logic(g, 5)) and g.item_count(2944) == 1)
	# 米拉：深渊地图、胜利奖励、第 75 场；再调一次不重掷；发得进背包
	var m := _with(168)
	_set_fails(m, 2903, 74)
	var lg := _logic(m, 37)
	var stones := func(): return (lg.rewards().drops as Array).filter(func(d): return int(d.kind) == 1 and int(d.id) == 2903).size()
	_check("mira_75", stones.call() == 1 and stones.call() == 1 and XTianqiDrop.stone_fails(m, 2903) == 0)
	lg.grant(lg.rewards())
	_check("mira_in_bag", m.item_count(2903) == 1, m.item_count(2903))
	var m2 := _with(168)
	_set_fails(m2, 2903, 74)
	_check("mira_not_abyss", XMira.abyss_bonus(_logic(m2, 4)).is_empty() and XTianqiDrop.stone_fails(m2, 2903) == 74)
	# 西游档：存档里怎么写都不算保底
	var x := XState.new_game_blank()
	XState.current = x
	x.add_actor(171)
	_check("xiyou_no_pity", not STONES.keys().any(func(id): return XTianqiDrop.stone_counts(x, id)) and not x.flags.has("tianqi"))


# ---- 四、公共事件 1439 ----

func _run_1439(s: XState) -> Array:
	var host := Host.new()
	add_child(host)
	var interp := MVInterpreter.new(host, 162, 0, [{"code": 117, "indent": 0, "parameters": [1439]}, {"code": 0, "indent": 0, "parameters": []}])
	await interp.run()
	host.queue_free()
	return [host.toasts, interp.skipped]


func _swords(s: XState) -> int:
	return s.gear.filter(func(g): return str(g.get("kind", "")) == "weapon" and int(g.get("base", 0)) == 2024).size()


func _boss_event() -> void:
	var raw: Array = XDB.rec("CommonEvents", 1439).list
	var before := JSON.stringify(raw)
	XDungeon.battle = {}
	MVInterpreter.fixed_random = 0.0  # 每个「掷 1～N」都得 1：天顶剑那一段原来必中
	for key in DIFFS:
		var s := Kit.new_game(key)
		s.map_id = 162
		var n0 := s.item_count(1639)
		var out: Array = await _run_1439(s)
		_check("ticket_%s" % key, s.item_count(1639) - n0 == TICKETS[key], s.item_count(1639) - n0)
		_check("ticket_toast_%s" % key, out[0].any(func(t): return t.contains("%d肝帝积分券" % TICKETS[key])), out[0])
		_check("no_sword_%s" % key, _swords(s) == 0 and not out[0].any(func(t): return t.contains("天顶剑")), out[0])
		_check("nothing_new_skipped_%s" % key, not out[1].any(func(e): return str(e.text).contains("XTianqiDrop")), out[1])
	# 命座石：在队第 88 场必出、计数清零、颗数照记；第 87 场前没出只加计数；拿满 6 颗整段不掷
	MVInterpreter.fixed_random = 0.999
	for row in [[2894, 107, 1460], [2895, 120, 1466]]:
		var id := int(row[0])
		var s := _with(int(row[1]))
		s.map_id = 162
		_set_fails(s, id, 87)
		var out: Array = await _run_1439(s)
		_check("constellation_88_%d" % id, s.item_count(id) == 1 and int(s.variable(row[2])) == 1 and XTianqiDrop.stone_fails(s, id) == 0, out[0])
		_check("constellation_toast_%d" % id, out[0].any(func(t): return t.contains("命座石")), out[0])
		s.set_variable(row[2], 6)
		_set_fails(s, id, 87)
		await _run_1439(s)
		_check("constellation_full_%d" % id, s.item_count(id) == 1 and XTianqiDrop.stone_fails(s, id) == 87)
		var ab := Kit.new_game()
		ab.map_id = 162
		_set_fails(ab, id, 87)
		await _run_1439(ab)
		_check("constellation_absent_%d" % id, ab.item_count(id) == 0 and XTianqiDrop.stone_fails(ab, id) == 87)
	MVInterpreter.fixed_random = -1.0
	# 关开关、西游档：拿到的就是原指令；原数据没被改
	var t := _with(107, "zhengdao")
	_check("list_changed_on", XTianqiDrop.boss_event_list(t, 1439, raw) != raw and is_same(XTianqiDrop.boss_event_list(t, 1440, raw), raw))
	_set_switch("STONE", false)
	_set_switch("BOSS", false)
	_check("list_both_off", is_same(XTianqiDrop.boss_event_list(t, 1439, raw), raw))
	_set_switch("STONE", true)
	_set_switch("BOSS", true)
	_set_switch("MASTER", false)
	_check("list_master_off", is_same(XTianqiDrop.boss_event_list(t, 1439, raw), raw))
	_set_switch("MASTER", true)
	var x := XState.new_game_blank()
	XState.current = x
	_check("list_xiyou", is_same(XTianqiDrop.boss_event_list(x, 1439, raw), raw))
	_check("raw_untouched", JSON.stringify(XDB.rec("CommonEvents", 1439).list) == before)


# ---- 五、状态页 ----

## 西游写法另写一遍
func _old_rate(s: XState) -> String:
	var ds := 1.0
	for m in s.battle_members():
		for v in m.passive_values("passiveIRUP"):
			ds += float(v) * 0.01 * ds
	return "%d%%" % int(XPower.js_round(XEquipSuits.reward(s.members(), 1, 2) * ds * 100))


func _status() -> void:
	var s := Kit.new_game("zhengdao")
	var a: XActor = s.battle_members()[0]
	_check("status_zero", XStatusPage.drop_rate_text() == "%d/195%%" % roundi(XTianqiDrop.party_mult(s) * 100.0), XStatusPage.drop_rate_text())
	var tiers = XTianqiDrop.table().bonus.tiers
	a.add_state(45)
	a.learn_skill(509)
	_check("status_tracks_party_mult", XTianqiDrop.party_bonus(s) > 0.0 and XStatusPage.drop_rate_text().begins_with("%d" % roundi(XTianqiDrop.party_mult(s) * 100.0)), [XTianqiDrop.party_bonus(s), XStatusPage.drop_rate_text()])
	# 把落档表换成一档 +300%（只在测试里），看封顶写法
	XTianqiDrop.table().bonus["tiers"] = [[1000.0, 300.0]]
	var capped := XTianqiDrop.party_mult(s)
	print("STATUS 封顶样例 ", capped, " ", XStatusPage.drop_rate_text())
	_check("status_cap", XStatusPage.drop_rate_text() == "195% 满" and capped == 1.95, [capped, tiers])
	XTianqiDrop.table().bonus["tiers"] = tiers
	XTianqiDrop.BASE_CURVE_V10 = false
	_check("status_no_cap", XStatusPage.drop_rate_text() == "%d%%" % roundi(XTianqiDrop.party_mult(s) * 100.0), XStatusPage.drop_rate_text())
	XTianqiDrop.BASE_CURVE_V10 = true
	for sw in ["STATUS", "MASTER"]:
		_set_switch(sw, false)
		_check("status_off_%s" % sw, XStatusPage.drop_rate_text() == _old_rate(s), [XStatusPage.drop_rate_text(), _old_rate(s)])
		_set_switch(sw, true)
	# 摆放：放宽的两格左沿都在数值列左沿、不压名字；关开关回到原来的框（掉率 80 宽、天启注视以原中线两边溢出）
	var gaze_on := _cell(a, XTianqiBase.GAZE_NAME)
	var drop_on := _cell(a, "全队掉宝率")
	_check("status_cells_on", not gaze_on.is_empty() and gaze_on[1].x == drop_on[1].x and gaze_on[1].x >= gaze_on[0].x + gaze_on[0].w and gaze_on[1].x + gaze_on[1].w <= 1252.0, [gaze_on, drop_on])
	for sw in ["STATUS", "MASTER"]:
		_set_switch(sw, false)
		var g0 := _cell(a, XTianqiBase.GAZE_NAME)
		var d0 := _cell(a, "全队掉宝率")
		_check("status_cells_off_%s" % sw, d0[1].w == 80.0 and d0[1].x == drop_on[1].x and g0[1].x + g0[1].w / 2.0 == d0[1].x + 40.0 and g0[1].w == gaze_on[1].w, [g0, d0])
		_set_switch(sw, true)
	var x := XState.new_game_blank()
	XState.current = x
	x.add_actor(1)
	x.actor(1).add_state(45)
	x.actor(1).learn_skill(509)
	_check("status_xiyou", XStatusPage.drop_rate_text() == _old_rate(x) and not XStatusPage.drop_rate_text().contains("/"), XStatusPage.drop_rate_text())


## 「加成与抗性」页里名字是 label 的那一格：[名字的框, 数值的框]
func _cell(a: XActor, label: String) -> Array:
	var ops := XStatusPage._resist_ops(a)
	for i in ops.size() - 1:
		if str(ops[i][0]) == "text" and str(ops[i][1]) == label:
			return [{"x": float(ops[i][2]), "w": float(ops[i][4])}, {"x": float(ops[i + 1][2]), "w": float(ops[i + 1][4])}]
	return []


# ---- 六、特效分档 ----

func _gear(kind: String, id: int) -> Dictionary:
	var g := XDB.rec("Weapons" if kind == "weapon" else "Armors", id).duplicate()
	g["kind"] = kind
	g["base"] = id
	return g


func _fx_all(s: XState) -> Dictionary:
	var out := {}
	for kind in ["weapon", "armor"]:
		for r in XDB.table("Weapons" if kind == "weapon" else "Armors"):
			if r is Dictionary and str(r.get("name", "")) != "":
				out["%s:%d" % [kind, int(r.id)]] = XDropFx.classify(_gear(kind, int(r.id)), s)
	for r in XDB.table("Items"):
		if r is Dictionary and str(r.get("name", "")) != "":
			out["item:%d" % int(r.id)] = XDropFx.classify(r, s)
	return out


func _fx() -> void:
	var tq := Kit.new_game("zhengdao")
	XDropFx.reload_rules()
	var v10: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(XDropFx.TIANQI_RULES_PATH)).v10
	var on := _fx_all(tq)
	var four := on.keys().filter(func(k): return on[k] == 4)
	four.sort()
	_check("fx_tier4_three", four == ["armor:4486", "armor:4536", "armor:4538"], four)
	# 神话收藏：原来两件，D492 的四件跟着升到第 3 档（T834 合批）
	_check("fx_tier3_myth", ["weapon:2003", "armor:4279", "weapon:2011", "armor:4483", "armor:7997", "armor:7998"].all(func(k): return on[k] == 3))
	_check("fx_tier2_rare", ["weapon:4002", "armor:4521", "weapon:467", "weapon:1819", "item:2903", "item:2935", "item:2937", "item:2944"].all(func(k): return on[k] == 2))
	_check("fx_tier1_random_boss", ["weapon:1829", "armor:4285", "weapon:1856", "armor:4332"].all(func(k): return on[k] == 1))
	# 全部不朽逐件：点名的按名单，没点名的一律第 1 档（带 <dh:N> 的也是）
	var off := []
	var plain := 0
	var with_dh := 0
	var named := 0
	for kind in ["weapon", "armor"]:
		for r in XDB.table("Weapons" if kind == "weapon" else "Armors"):
			if not r is Dictionary or str(r.get("name", "")) == "":
				continue
			var k := "%s:%d" % [kind, int(r.id)]
			var g := _gear(kind, int(r.id))
			if XQuality.show_grade(g) != 5 or XTianqiQiyinEquip.is_qiyin(g):
				continue
			var listed: bool = v10.tiers.has(k)
			named += 1 if listed else 0
			plain += 0 if listed else 1
			with_dh += 1 if not listed and (g.get("meta", {}) as Dictionary).has("dh") else 0
			if on[k] != (int(v10.tiers[k]) if listed else 1):
				off.append([k, on[k]])
	print("FX 不朽 点名 ", named, " 没点名 ", plain, " 其中带 dh ", with_dh)
	_check("fx_immortal_each", off.is_empty() and plain > 600 and with_dh > 500, [off.size(), off.slice(0, 8), plain, with_dh])
	_check("fx_immortal_sure_drops", ["weapon:1867", "weapon:1868", "weapon:1869", "weapon:1913", "armor:4331"].all(func(k): return on[k] == 1 and not v10.tiers.has(k)))
	_check("fx_books_scrolls", [1654, 1655, 1657, 1659, 1667, 1674, 1718].all(func(i): return on["item:%d" % i] == 1))
	_check("fx_dynamic_books", [3103, 3104, 3105].all(func(i): return not XDB.rec("Items", i).is_empty() and XDropFx.classify(XDB.rec("Items", i), tq) == 1))
	var missing := (v10.tiers as Dictionary).keys().filter(func(k): return not on.has(k))
	print("FX 表里有、数据库没有的 ", missing)
	# 西游表怎么改，启封档都不动
	XDropFx._ensure_rules()
	var classic := XDropFx._rules_classic
	XDropFx._rules_classic = {}
	_check("fx_ignores_xiyou_table", _fx_all(tq) == on)
	XDropFx._rules_classic = classic
	# 关开关：两表取高，和旧写法逐件相同
	var old := {}
	var tab: Dictionary = XDropFx._rules_tianqi.tiers
	for sw in ["FX", "MASTER"]:
		_set_switch(sw, false)
		old[sw] = _fx_all(tq)
		_set_switch(sw, true)
	var bad := []
	for k in old.FX:
		var e := maxi(int(classic.tiers.get(k, -1)), int(tab.get(k, -1)))
		if e >= 0 and int(old.FX[k]) < e:
			bad.append([k, e, old.FX[k]])
	_check("fx_off_is_max", bad.is_empty() and old.FX == old.MASTER, bad.slice(0, 5))
	# 西游档：开关怎么拨、启封表在不在，都一样
	var x := XState.new_game_blank()
	XState.current = x
	var xa := _fx_all(x)
	_set_switch("FX", false)
	var xb := _fx_all(x)
	_set_switch("FX", true)
	var keep := XDropFx._rules_tianqi
	XDropFx._rules_tianqi = {}
	var xc := _fx_all(x)
	XDropFx._rules_tianqi = keep
	_check("fx_xiyou_same", xa == xb and xa == xc)
