extends Node
## T813 非天「剑*唯一」与妖族／魔族队伍卡顿：提速改动全开 vs 全关逐段一致专项。
## 六个开关：XFormulaProgram.FAST_DETACHED（变量表免逐格查）、XFormulaExecution.PURE_READ_WINDOW（纯公式整条只读窗口）、
## XBattleLogic.FORMULA_NO_AFTER（实战公式免 after 快照）、XDamage.SELF_RATE_MEMO（独立乘区按备注记忆）、
## XDamage.CALC_PURE_WINDOW（预估纯公式整段只读窗口）、XActionSequence.FEITIAN_COMPACT（非天剑*唯一中间段紧凑节奏，只动画面）。
## 覆盖：
## 1) 147 剑*唯一 10485／10075：单敌、8 敌、满编、高练度（双方各挂 10 个状态）、妖／魔／混编种族——每段目标、伤害、记账、暴击、
##    状态增减、倒下、整份日志（去掉画面键 compact_hit／wait_after／quiet_status）、全部随机数流水、行动后双方 HP/MP/TP/状态全等；
##    段数（命中条数）、弹字条数不减；
## 2) 其他角色常用招（1:160、2:161、3:312、4:163）同样全等；带 SelfPhysRate 状态时独立乘区全等；
## 3) 妖族队伍 AI 选招（XSmartAI.choose）逐人逐回合选招、目标全等；
## 4) 天启篇：同一组开关开关结果全等、不记紧凑；
## 5) _detached 快写法与原写法逐项同判（对象、Callable、Signal、深度 64／65 边界、大数组记忆后再塞对象）；
## 6) 紧凑只记在每组中间段（13 段单敌 9 段、带 wait_after 2）、关开关或换角色不记；
## 7) 真实 XBattleScene 播放 13 段单敌：流式零失配、弹字条数相同、帧数明显下降。
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const ACTOR_ID := 147
const BIG_HP := 1e15
const COMBO_SKILLS := [7143, 7144, 7145]
const PARTY := [1, 2, 3, 4]
const PRESENT_KEYS := ["compact_hit", "wait_after", "quiet_status"]

var passed := 0
var total := 0


func check(tag: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", tag, " ", str(detail).left(600))


func _ready() -> void:
	_run.call_deferred()


func _set_all(on: bool) -> void:
	XFormulaProgram.FAST_DETACHED = on
	XFormulaExecution.PURE_READ_WINDOW = on
	XBattleLogic.FORMULA_NO_AFTER = on
	XDamage.SELF_RATE_MEMO = on
	XDamage.CALC_PURE_WINDOW = on
	XActionSequence.FEITIAN_COMPACT = on
	XFormulaProgram._clean_big = []
	XFormulaProgram._clean_depth = -1
	XDamage._self_rate_memo.clear()


func _reset_seen() -> void:
	XConfig.ensure_loaded()
	var seen: Array = XConfig._values.codexWhisperSeen as Array
	seen.clear()
	for k in ["rift1", "rift2", "rift3", "rift4"]:
		seen.append(k)
	XRift._mark_visit.clear()


func _biggest_troop() -> int:
	var best := 2
	var n := 0
	var t = XDB.table("Troops")
	for r in (t if t is Array else []):
		if r is Dictionary and (r.get("members", []) as Array).size() > n:
			n = (r.members as Array).size()
			best = int(r.id)
	return best


## full：满编（147＋1～4）；learned：学满 7143～7145（13 段）；races：队伍下标 → 种族（-1 无）；feitian：首位是不是 147（否则 5）
func _state(full: bool, learned: bool, races := {}, feitian := true) -> XState:
	seed(813001)
	var s := XState.new_game(int(XDB.plugin("Vitsuno_Difficulty").get("Init Difficulty ID", 2)), 1, [8])
	s.set_switch(2494, true)
	s.party.clear()
	s.battle_slots.clear()
	s.actor_max_level = 99
	XState.current = s
	_reset_seen()
	XRift.clear_cache()
	var ids: Array = ([ACTOR_ID] if feitian else [5]) + (PARTY if full else [])
	for i in ids.size():
		s.add_actor(ids[i])
		var a: XActor = s.actor(ids[i])
		a.change_level(99)
		if ids[i] == ACTOR_ID:
			for k in ([10080, 10081, 10075, 10485] + (COMBO_SKILLS if learned else [])):
				a.learn_skill(k)
			a.mastery_levels[10485] = 5
			a.mastery_levels[10075] = 5
		XRace.state(s).actors[str(a.actor_id)] = {"race": int(races.get(i, -1)), "rank": 7, "free": true, "blood": true, "legacy": []}
		XRace.sync(s, a)
		a.add_param(0, 1e9)
		a.param_mark_dirty()
		a.param_refresh()
		a.recover_all()
	s.init_battle_slots()
	return s


func _logic(troop: int, s: XState, states := 0, self_rate_state := 0) -> XBattleLogic:
	var logic := XBattleLogic.new()
	logic.setup(troop, s, XBattleRandom.create("0000000000000813"))
	for e in logic.enemies:
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] += BIG_HP
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()
	logic.troop_events()
	for b in logic.actors + logic.enemies:
		for i in states:
			b.add_state(1431 + i)
	if self_rate_state > 0:
		for a in logic.actors:
			a.add_state(self_rate_state)
	return logic


## 记录里的对象换成名字、去掉画面键，留下可逐项 == 比较的结构
func _ser(v, depth := 0):
	if depth > 12:
		return "…"
	if v is XBattler:
		return "B:%s:%d" % [v.display_name(), v.actor_id if v is XActor else (v.enemy_id if v is XEnemy else -1)]
	if v is Object:
		return "O:" + v.get_class()
	if v is Callable:
		return "callable"
	if v is Dictionary:
		var out := {}
		for k in v:
			if k is String and PRESENT_KEYS.has(k):
				continue
			out[_ser(k, depth + 1) if k is Object else k] = _ser(v[k], depth + 1)
		return out
	if v is Array:
		return v.map(func(x): return _ser(x, depth + 1))
	return v


func _count(logs: Array) -> Dictionary:
	var hits := 0
	var popups := 0
	var compact := 0
	var waits := []
	var rows := []
	for l in logs:
		if l is Dictionary and str(l.get("type", "")) == "hit":
			hits += int(l.get("combo_hits", 1))
			popups += (l.get("popupQueue", []) as Array).size() + (l.get("extra", []) as Array).size() + (l.get("extra_popups", []) as Array).size()
			if bool(l.get("compact_hit", false)):
				compact += 1
				waits.append(int(l.get("wait_after", -1)))
			rows.append([_ser(l.target), l.get("hp"), l.get("record_hp"), l.get("state_value"), l.get("critical", false), l.get("missed", false), l.get("evaded", false), _ser(l.get("added", [])), _ser(l.get("removed", [])), l.get("died", false)])
	return {"hits": hits, "popups": popups, "compact": compact, "waits": waits, "rows": rows}


## 跑一次：返回逐段行、整份日志、随机数流水、行动后读数
func _act_once(s: XState, troop: int, actor_id: int, sid: int, states := 0, self_rate_state := 0) -> Dictionary:
	for x in s.battle_members():
		x.recover_all()
	var logic := _logic(troop, s, states, self_rate_state)
	var a: XActor = s.actor(actor_id)
	a.mp = a.mmp
	a.tp = 100.0
	a.cooldowns.clear()
	a.warmups.clear()
	var t0 := Time.get_ticks_usec()
	var logs: Array = logic.act(a, XDB.rec("Skills", sid), logic.enemies[0])
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var c := _count(logs)
	var after := []
	for b in logic.actors + logic.enemies:
		after.append([b.hp, b.mp, b.tp, b.state_ids.duplicate(), b.shield])
	c.merge({"logs": _ser(logs), "random": logic.random.snapshot(), "after": after, "ms": ms})
	return c


func _pair(tag: String, make: Callable, troop: int, actor_id: int, sid: int, states := 0, self_rate_state := 0) -> Array:
	_set_all(false)
	var off: Dictionary = _act_once(make.call(), troop, actor_id, sid, states, self_rate_state)
	_set_all(true)
	var on: Dictionary = _act_once(make.call(), troop, actor_id, sid, states, self_rate_state)
	check(tag + ".hits", on.hits == off.hits and on.hits > 0, [on.hits, off.hits])
	check(tag + ".popups", on.popups == off.popups, [on.popups, off.popups])
	check(tag + ".rows", on.rows == off.rows, [on.rows.slice(0, 3), off.rows.slice(0, 3)])
	check(tag + ".logs", on.logs == off.logs, [(on.logs as Array).size(), (off.logs as Array).size()])
	check(tag + ".random", on.random == off.random, [on.random.get("serial"), off.random.get("serial")])
	check(tag + ".after", on.after == off.after, [on.after.slice(0, 2), off.after.slice(0, 2)])
	print("T813 %s 段=%d 关=%.1fms 开=%.1fms" % [tag, on.hits, off.ms, on.ms])
	return [off, on]


func _test_feitian_parity(big: int) -> void:
	for sid in [10485, 10075]:
		_pair("ft%d.单敌4段" % sid, func(): return _state(false, false), 70, ACTOR_ID, sid)
		var p := _pair("ft%d.单敌13段" % sid, func(): return _state(false, true), 70, ACTOR_ID, sid)
		check("ft%d.单敌13段.compact9" % sid, p[1].compact == 9 and p[0].compact == 0, [p[1].compact, p[0].compact])
		check("ft%d.单敌13段.wait2" % sid, (p[1].waits as Array).all(func(w): return w == XActionSequence.FEITIAN_COMPACT_WAIT), p[1].waits)
		var q := _pair("ft%d.满编8敌" % sid, func(): return _state(true, true), big, ACTOR_ID, sid)
		check("ft%d.满编8敌.104段" % sid, q[1].hits == 104 and q[1].compact == 72, [q[1].hits, q[1].compact])
		_pair("ft%d.高练度8敌" % sid, func(): return _state(true, true), big, ACTOR_ID, sid, 10)
	_pair("ft10485.妖", func(): return _state(true, true, {0: 1}), big, ACTOR_ID, 10485)
	_pair("ft10485.魔", func(): return _state(true, true, {0: 3}), big, ACTOR_ID, 10485)
	_pair("ft10485.非天妖＋队友妖魔", func(): return _state(true, true, {0: 1, 1: 1, 2: 1, 3: 3, 4: 3}), big, ACTOR_ID, 10485)
	_pair("ft10485.SelfPhysRate", func(): return _state(true, true), big, ACTOR_ID, 10485, 0, 1077)


func _test_others_parity(big: int) -> void:
	for pair in [[1, 160], [2, 161], [3, 312], [4, 163]]:
		_pair("other%d:%d" % pair, func(): return _state(true, true, {1: 1, 2: 3, 3: 1, 4: 3}), big, pair[0], pair[1])
	_pair("other1:160.SelfPhysRate", func(): return _state(true, true), big, 1, 160, 0, 1077)


## 妖族队伍：自动选招三回合逐人对比（选招、目标、结算全等）
func _ai_run(big: int) -> Array:
	var s := _state(true, true, {0: 1, 1: 1, 2: 1, 3: 3, 4: 3})
	var logic := _logic(big, s)
	logic.auto = true
	var out := []
	for round in 3:
		logic.turn = round + 1
		for a in s.battle_members():
			a.mp = a.mmp
			a.tp = 100.0
			a.cooldowns.clear()
			a.warmups.clear()
			var pick: Dictionary = XSmartAI.choose(logic, a)
			var sk: Dictionary = pick.get("skill", {})
			if sk.is_empty():
				sk = a.attack_skill()
			var tgt = pick.get("target")
			var logs: Array = logic.act(a, sk, tgt if tgt != null else logic.enemies[0])
			out.append([a.actor_id, int(sk.get("id", 0)), _ser(tgt), _count(logs).rows])
	out.append(logic.random.snapshot())
	return out


func _test_ai_parity(big: int) -> void:
	_set_all(false)
	var off := _ai_run(big)
	_set_all(true)
	var on := _ai_run(big)
	check("ai.race_party", on == off, [on.slice(0, 3).map(func(x): return x.slice(0, 3)), off.slice(0, 3).map(func(x): return x.slice(0, 3))])


func _test_tianqi() -> void:
	var run := func() -> Array:
		var tq := XState.new_game(2, 1, [8, 9, 10])
		tq.flags["tianqi"] = {"rules": 1}
		tq.map_id = 152
		XState.current = tq
		var logic := XBattleLogic.new()
		logic.setup(454, tq, XBattleRandom.create("0000000000000813"))
		var res := []
		for a in logic.actors:
			if not a.is_alive():
				continue
			var sk: Dictionary = a.attack_skill()
			var logs: Array = logic.act(a, sk, logic.enemies[0])
			var c := _count(logs)
			res.append([a.actor_id, c.rows, c.compact])
		for e in logic.enemies:  # 敌人出手：怪物技能多是纯公式，走 VM＋只读窗口
			if not e.is_alive():
				continue
			var acts: Array = (e.data().get("actions", []) as Array)
			var sid := int(acts[0].skillId) if not acts.is_empty() else 1
			var tgt = null
			for a in logic.actors:
				if a.is_alive():
					tgt = a
					break
			if tgt == null:
				break
			res.append([_count(logic.act(e, XDB.rec("Skills", sid), tgt)).rows, sid])
		for b in logic.actors + logic.enemies:
			res.append([b.hp, b.mp, b.tp, b.state_ids.duplicate()])
		res.append(logic.random.snapshot())
		return res
	_set_all(false)
	run.call()  # 头一次建天启篇档会补建数据（角色 HP／MP 与之后不同），先跑一遍热身
	var off: Array = run.call()
	var off2: Array = run.call()
	check("tianqi.deterministic", off == off2, _diff(off, off2))
	_set_all(true)
	var on: Array = run.call()
	check("tianqi.same", on == off and on.size() > 2, _diff(on, off))
	if on != off:
		for sw in ["FAST_DETACHED", "PURE_READ_WINDOW", "FORMULA_NO_AFTER", "SELF_RATE_MEMO", "CALC_PURE_WINDOW"]:
			_set_all(false)
			match sw:
				"FAST_DETACHED": XFormulaProgram.FAST_DETACHED = true
				"PURE_READ_WINDOW": XFormulaExecution.PURE_READ_WINDOW = true
				"FORMULA_NO_AFTER": XBattleLogic.FORMULA_NO_AFTER = true
				"SELF_RATE_MEMO": XDamage.SELF_RATE_MEMO = true
				"CALC_PURE_WINDOW": XDamage.CALC_PURE_WINDOW = true
			print("T813 tianqi only ", sw, " same=", run.call() == off)
	var compact := 0
	for r in on:
		if r is Array and r.size() == 3 and r[2] is int:
			compact += int(r[2])
	check("tianqi.no_compact", compact == 0, compact)
	# 天启篇存档下 147 剑*唯一也不记紧凑
	var tq := XState.new_game(2, 1, [8])
	tq.flags["tianqi"] = {"rules": 1}
	XState.current = tq
	tq.add_actor(ACTOR_ID)
	var seq := XActionSequence.new()
	var logic := XBattleLogic.new()
	logic.state = tq
	seq.logic = logic
	seq.user = tq.actor(ACTOR_ID)
	seq.skill = XDB.rec("Skills", 10485)
	check("tianqi.compact_off", not seq._feitian_compact_on(), true)


func _diff(a: Array, b: Array) -> Array:
	for i in mini(a.size(), b.size()):
		if a[i] != b[i]:
			return [i, str(a[i]).left(300), str(b[i]).left(300)]
	return [a.size(), b.size()]


func _test_detached() -> void:
	_set_all(true)
	var node := Node.new()
	var deep := []
	var cur := deep
	for i in 70:
		var nxt := [1]
		cur.append(nxt)
		cur = nxt
	var d63 := []
	cur = d63
	for i in 63:
		var nxt := []
		cur.append(nxt)
		cur = nxt
	cur.append(5)
	var d64 := []
	cur = d64
	for i in 64:
		var nxt := []
		cur.append(nxt)
		cur = nxt
	cur.append(5)
	var big := []
	big.resize(5000)
	big.fill(0)
	big[1580] = 3.0
	big[7] = "文字"
	big[9] = [1, 2, {"k": 3}]
	var cases := [[], {}, [1, "a", null, 2.5], [node], {"a": node}, {node: 1}, [func(): return 1], [tree_exiting], {"x": [[{"y": [node]}]]},
		deep, d63, d64, big, {"v": big, "s": {}}, PackedFloat64Array([1, 2]), [PackedStringArray(["a"])]]
	for i in cases.size():
		check("detached.case%d" % i, XFormulaProgram._detached(cases[i]) == XFormulaProgram._detached_slow(cases[i]), [i, XFormulaProgram._detached(cases[i]), XFormulaProgram._detached_slow(cases[i])])
	# 大数组记下干净副本后再塞对象：必须判出来（记的是深拷贝，不是引用）
	check("detached.big_clean", XFormulaProgram._detached(big) and XFormulaProgram._detached(big), true)
	big[4000] = node
	check("detached.big_dirty", not XFormulaProgram._detached(big) and not XFormulaProgram._detached({"v": big}), true)
	big[4000] = 0
	check("detached.big_clean_again", XFormulaProgram._detached(big), true)
	var nested := [big.duplicate()]
	check("detached.big_nested_memo", XFormulaProgram._detached(nested) == XFormulaProgram._detached_slow(nested), true)
	# 记忆在浅深度记下，深处同一张表照样要按深度判
	var wrap: Array = big.duplicate()
	for i in 63:
		wrap = [wrap]
	check("detached.deep_big", XFormulaProgram._detached(wrap) == XFormulaProgram._detached_slow(wrap), [XFormulaProgram._detached(wrap), XFormulaProgram._detached_slow(wrap)])
	# 纯标量大数组：记一份、下次命中；塞对象当场判出来
	var flat_big := []
	flat_big.resize(5000)
	flat_big.fill(0)
	XFormulaProgram._clean_big = []
	XFormulaProgram._clean_depth = -1
	check("detached.flat_memo", XFormulaProgram._detached(flat_big) and XFormulaProgram._clean_big.size() == 5000 and XFormulaProgram._detached(flat_big), true)
	flat_big[4000] = node
	check("detached.flat_dirty", not XFormulaProgram._detached(flat_big), true)
	# 真实变量表必须是纯标量，记忆才用得上（提速不丢）
	var table: Array = _state(true, true).variable_array()
	XFormulaProgram._clean_big = []
	XFormulaProgram._clean_depth = -1
	check("detached.variable_table_memo", XFormulaProgram._detached(table) and XFormulaProgram._clean_big.size() == table.size() and table.size() >= XFormulaProgram.CLEAN_MEMO_MIN, table.size())
	# 复核 P2-1：先放行一个嵌套 55 层的干净大数组，再换成第 55 层含对象／嵌套 66 层的，引擎比较会到递归上限，不能误放行
	var clean55 := _nested_big(55, 5)
	for row in [["deep55_object", _nested_big(55, node)], ["deep66", _nested_big(66, 5)]]:
		XFormulaProgram._clean_big = []
		XFormulaProgram._clean_depth = -1
		check("detached.%s_clean_first" % row[0], XFormulaProgram._detached(clean55) and XFormulaProgram._detached_slow(clean55), true)
		var fast := XFormulaProgram._detached(row[1])
		var slow := XFormulaProgram._detached_slow(row[1])
		check("detached.%s" % row[0], not fast and not slow, [fast, slow])
	node.free()


## 300 格大数组，最后一格往下嵌套 levels 层子数组，最里面放 leaf。
func _nested_big(levels: int, leaf) -> Array:
	var out := []
	out.resize(300)
	out.fill(0)
	var cur := out
	for i in levels:
		var nxt := []
		cur.append(nxt)
		cur = nxt
	cur.append(leaf)
	return out


func _test_self_rates() -> void:
	var s := _state(true, true)
	var logic := _logic(70, s, 0, 1077)
	for a in logic.actors:
		XDamage.SELF_RATE_MEMO = false
		var off := XDamage._self_rates(a, false)
		XDamage.SELF_RATE_MEMO = true
		XDamage._self_rate_memo.clear()
		var on1 := XDamage._self_rates(a, false)
		var on2 := XDamage._self_rates(a, false)
		check("self_rates.%d" % a.actor_id, on1 == off and on2 == off, [on1, on2, off])
	check("self_rates.has_rate", XDamage._self_rates(logic.actors[0], false) != [1.0, 1.0], XDamage._self_rates(logic.actors[0], false))


func _test_compact_scope() -> void:
	_set_all(true)
	var s := _state(true, true)
	var r := _act_once(s, 70, 1, 160)
	check("compact.other_actor_none", r.compact == 0, r.compact)


func _scene_once(compact: bool) -> Dictionary:
	_set_all(true)
	XActionSequence.FEITIAN_COMPACT = compact
	var s := _state(false, true)
	var scene := XBattleScene.new()
	scene.setup(70, true, false, XDB.map(5))
	add_child(scene)
	for i in 1200:
		await get_tree().physics_frame
		if scene.inputting:
			break
	var logic := scene.logic
	for e in logic.enemies:
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] += BIG_HP
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()
	var a: XActor = s.actor(ACTOR_ID)
	a.mp = a.mmp
	a.tp = 100.0
	var sk := XDB.rec("Skills", 10485)
	var done := [false]
	var st := XBattleStream.start(logic, a, sk, logic.enemies[0])
	scene._stream = st
	var play := func():
		await scene._play(st.out)
		scene._stream_finish()
		done[0] = true
	var f0 := Engine.get_physics_frames()
	play.call()
	for i in 6000:
		if done[0]:
			break
		await get_tree().physics_frame
	var out := {"frames": Engine.get_physics_frames() - f0, "mismatches": st.mismatches, "done": done[0]}
	out.merge(_count(st.out))
	scene.queue_free()
	for i in 3:
		await get_tree().physics_frame
	return out


func _test_scene() -> void:
	var off: Dictionary = await _scene_once(false)
	var on: Dictionary = await _scene_once(true)
	check("scene.done", on.done and off.done, [on.done, off.done])
	check("scene.no_mismatch", on.mismatches == 0 and off.mismatches == 0, [on.mismatches, off.mismatches])
	check("scene.hits_popups", on.hits == off.hits and on.hits == 13 and on.popups == off.popups, [on.hits, off.hits, on.popups, off.popups])
	check("scene.compact", on.compact == 9 and off.compact == 0, [on.compact, off.compact])
	check("scene.faster", on.frames < off.frames * 0.75, [on.frames, off.frames])
	print("T813 画面 13段单敌 帧数 关=%d 开=%d" % [off.frames, on.frames])


func _run() -> void:
	TestEnv.isolate("xiyou_t813_feitian_lag", false)
	XTestMode.set_enabled(false)
	var big := _biggest_troop()
	_test_detached()
	_test_self_rates()
	_test_feitian_parity(big)
	_test_others_parity(big)
	_test_ai_parity(big)
	_test_compact_scope()
	_test_tianqi()
	await _test_scene()
	_set_all(true)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)
