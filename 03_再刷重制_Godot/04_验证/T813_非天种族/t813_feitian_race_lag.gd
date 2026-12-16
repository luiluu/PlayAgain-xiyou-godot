extends Node
## T813 探针：西游档 147 非天「剑*唯一」与种族（妖／魔等）队伍的战斗耗时。只量不断言（结果摘要 hash 供改前改后比对）。
## T813_ONLY=feitian|race|scene|all；T813_OFF=1 关掉 T813 的开关
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const ACTOR_ID := 147
const BIG_HP := 1e15
const COMBO_SKILLS := [7143, 7144, 7145]
const PARTY := [1, 2, 3, 4]
const RACE_NAME := {-1: "无", 0: "神", 1: "妖", 2: "人", 3: "魔", 4: "鬼", 5: "灵", 6: "蛮"}


func _ready() -> void:
	_run.call_deferred()


func emit(row: Dictionary) -> void:
	print("T813 ", JSON.stringify(row))


func _biggest_troop() -> int:
	var best := 2
	var n := 0
	var t = XDB.table("Troops")
	for r in (t if t is Array else []):
		if r is Dictionary and (r.get("members", []) as Array).size() > n:
			n = (r.members as Array).size()
			best = int(r.id)
	return best


func _reset_seen() -> void:
	XConfig.ensure_loaded()
	var seen: Array = XConfig._values.codexWhisperSeen as Array
	seen.clear()
	for k in ["rift1", "rift2", "rift3", "rift4"]:
		seen.append(k)
	XRift._mark_visit.clear()


func _rig_enemies(logic: XBattleLogic) -> void:
	for e in logic.enemies:
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] += BIG_HP
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()


func _count_logs(logs: Array) -> Dictionary:
	var hits := 0
	var seqs := 0
	var anims := 0
	var waits := 0
	var wait_sum := 0
	var popups := 0
	var per_target := {}
	var compact := 0
	for l in logs:
		if not l is Dictionary:
			continue
		var ty := str(l.get("type", ""))
		if ty == "hit":
			if bool(l.get("compact_hit", false)):
				compact += 1
			var ch := int(l.get("combo_hits", 1))
			hits += ch
			var tid := (l.target as Object).get_instance_id()
			per_target[tid] = int(per_target.get(tid, 0)) + ch
			var pq: Array = l.get("popupQueue", [])
			var extra_n := (l.get("extra", []) as Array).size() + (l.get("extra_popups", []) as Array).size()
			var main_n := 0 if bool(l.get("suppress_main_popup", false)) else pq.size()
			popups += main_n + extra_n
		elif ty == "seq":
			seqs += 1
			var nm := str(l.get("name", ""))
			if nm.begins_with("ANIMATION ") or nm == "ACTION ANIMATION":
				anims += 1
			elif nm == "WAIT":
				waits += 1
				var args: Array = l.get("args", [])
				if not args.is_empty():
					wait_sum += int(str(args[0]).to_int())
	var max_per_target := 0
	for v in per_target.values():
		max_per_target = maxi(max_per_target, int(v))
	return {"log_rows": logs.size(), "hits": hits, "hits_per_target": max_per_target, "seq_entries": seqs, "anim_cmds": anims, "wait_cmds": waits, "wait_sum": wait_sum, "est_popups": popups, "compact": compact}

## lv：0＝刚拿到（不学 7143～7145，4 段），1＝学满 13 段，2＝学满＋攻击次数 +extra
func _state(full: bool, learned: bool, extra := 0, races := {}, blood := true, states := 0, feitian := true) -> XState:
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
		if extra > 0:
			var w: Dictionary = a.make_equip("weapon", 93)
			var traits: Array = (w.get("traits", []) as Array).duplicate(true)
			traits.append({"code": 34, "dataId": 0, "value": float(extra)})
			w["traits"] = traits
			if ids[i] == ACTOR_ID:
				a.equips[0] = w
		var r := int(races.get(i, -1))
		XRace.state(s).actors[str(a.actor_id)] = {"race": r, "rank": 7, "free": true, "blood": blood, "legacy": []}
		XRace.sync(s, a)
		a.add_param(0, 1e9)
		a.param_mark_dirty()
		a.param_refresh()
		a.recover_all()
	s.init_battle_slots()
	assert(s.battle_members().size() == ids.size())
	return s


func _digest(logs: Array, logic) -> String:
	var out := []
	for l in logs:
		if l is Dictionary and str(l.get("type", "")) == "hit":
			out.append([l.target.display_name(), l.get("record_hp"), l.get("hp"), l.get("state_value"), l.get("critical", false), l.get("added", []), l.get("removed", [])])
	for b in logic.enemies + logic.actors:
		out.append([b.hp, b.mp, b.tp, b.state_ids])
	return var_to_str(out).md5_text().left(10)


func _logic(troop: int, s: XState, states := 0):
	var logic := XBattleLogic.new()
	logic.setup(troop, s, XBattleRandom.create("0000000000000813"))
	_rig_enemies(logic)
	logic.troop_events()
	if states > 0:  # 高练度：每人挂一批增益，敌人挂一批
		for b in logic.actors + logic.enemies:
			for i in states:
				b.add_state(1431 + i)
	return logic


func _one(tag: String, troop: int, s: XState, a: XActor, sk: Dictionary, states := 0, reps := 5) -> Dictionary:
	var ms := []
	var row := {}
	for k in reps:
		if k > 0:
			for x in s.battle_members():
				x.recover_all()
		var logic = _logic(troop, s, states)
		a.mp = a.mmp
		a.tp = 100.0
		a.cooldowns.clear()
		a.warmups.clear()
		var t0 := Time.get_ticks_usec()
		var logs: Array = logic.act(a, sk, logic.enemies[0])
		ms.append((Time.get_ticks_usec() - t0) / 1000.0)
		if k == 0:
			row = _count_logs(logs)
			row.digest = _digest(logs, logic)
			var kinds := {}
			for l in logs:
				if l is Dictionary and not str(l.get("type", "")) in ["seq", "hit", "seq_phase", "seq_target", "seq_end"]:
					var ty := str(l.get("type", ""))
					kinds[ty] = int(kinds.get(ty, 0)) + 1
			row.kinds = kinds
	ms.sort()
	row.merge({"kind": "logic", "tag": tag, "troop": troop, "enemies": (XDB.rec("Troops", troop).get("members", []) as Array).size(),
		"skill": sk.id, "act_ms": ms[ms.size() / 2], "ms_per_hit": ms[ms.size() / 2] / maxf(1.0, row.hits)}, true)
	emit(row)
	return row


func _feitian(big: int) -> void:
	for troop in [70, big]:
		for sid in [10075, 10485]:
			for c in [["单人4段", false, false, 0, 0], ["单人13段", false, true, 0, 0], ["满编13段", true, true, 0, 0], ["满编13段高练度", true, true, 3, 10]]:
				var s := _state(c[1], c[2], c[3])
				_one(c[0], troop, s, s.actor(ACTOR_ID), XDB.rec("Skills", sid), c[4])


func _race(big: int) -> void:
	var base := XDB.rec("Skills", 10485)
	# 每次行动：全队同技能普攻／全体技各放一次
	for r in [-1, 1, 3, 2, 0, 4, 5, 6]:
		for n in ([0] if r == -1 else ([1, 3, 5] if r in [1, 3] else [5])):
			var races := {}
			for i in n:
				races[i] = r
			_race_case("%s×%d" % [RACE_NAME[r], n], big, races, true)
	_race_case("非天＋妖3＋魔2", big, {0: 1, 1: 1, 2: 1, 3: 3, 4: 3}, true)
	_race_case("非天魔＋妖4", big, {0: 3, 1: 1, 2: 1, 3: 1, 4: 1}, true)
	for c in [["无", {}], ["妖", {0: 1}], ["魔", {0: 3}], ["非天魔＋队友妖魔", {0: 3, 1: 1, 2: 1, 3: 3, 4: 3}]]:
		var s := _state(true, true, 3, c[1])
		_one("非天13段高练度·" + c[0], big, s, s.actor(ACTOR_ID), base, 10)


## 全队每人：自动选招一次＋普攻一次＋全体技一次；含选招（挂机／自动战斗的开销）
func _race_case(tag: String, troop: int, races: Dictionary, feitian: bool) -> void:
	var s := _state(true, true, 0, races, true, 0, feitian)
	var logic = _logic(troop, s, 0)
	logic.auto = true
	var t_choose := 0
	var t_act := 0
	var hits := 0
	var digest := []
	var by := {}
	for round in 3:
		logic.turn = round + 1
		for a in s.battle_members():
			a.mp = a.mmp
			a.tp = 100.0
			a.cooldowns.clear()
			a.warmups.clear()
			var t0 := Time.get_ticks_usec()
			var pick: Dictionary = XSmartAI.choose(logic, a)
			var t1 := Time.get_ticks_usec()
			var sk: Dictionary = pick.get("skill", {})
			if sk.is_empty():
				sk = a.attack_skill()
			var tgt = pick.get("target")
			var logs: Array = logic.act(a, sk, tgt if tgt != null else logic.enemies[0])
			var t2 := Time.get_ticks_usec()
			t_choose += t1 - t0
			t_act += t2 - t1
			by["%d:%d" % [a.actor_id, int(sk.id)]] = [snappedf((t1 - t0) / 1000.0, 0.1), snappedf((t2 - t1) / 1000.0, 0.1)]
			hits += int(_count_logs(logs).hits)
			digest.append(_digest(logs, logic))
	emit({"kind": "race", "tag": tag, "troop": troop, "acts": 15, "choose_ms_per_act": t_choose / 15000.0, "act_ms_per_act": t_act / 15000.0,
		"hits": hits, "us_per_hit": float(t_act) / maxf(1.0, hits), "digest": str(digest).md5_text().left(10), "by": by})


func _scene_case(tag: String, troop: int, sid: int, full: bool, learned: bool, extra: int, states: int, races: Dictionary, speed: int, anim := true) -> void:
	XConfig.set_flag("CombatSkillAnimation", anim)
	XConfig.set_battle_speed(speed)
	var s := _state(full, learned, extra, races)
	var scene := XBattleScene.new()
	scene.setup(troop, true, false, XDB.map(5))
	add_child(scene)
	for i in 1200:
		await get_tree().physics_frame
		if scene.inputting:
			break
	var logic := scene.logic
	_rig_enemies(logic)
	for b in logic.actors + logic.enemies:
		for i in states:
			b.add_state(1431 + i)
	var a: XActor = s.actor(ACTOR_ID)
	a.mp = a.mmp
	a.tp = 100.0
	a.cooldowns.clear()
	a.warmups.clear()
	var done := [false]
	var holder := [null]
	var sk := XDB.rec("Skills", sid)
	var play := func():
		if XBattleStream.PER_SEGMENT:
			scene._stream = XBattleStream.start(logic, a, sk, logic.enemies[0])
			holder[0] = scene._stream
			await scene._play(scene._stream.out)
			scene._stream_finish()
		else:
			await scene._play(logic.act(a, sk, logic.enemies[0]))
		done[0] = true
	var f0 := Engine.get_physics_frames()
	var w0 := Time.get_ticks_usec()
	var gaps := []
	var last := w0
	var peak := 0
	play.call()
	for i in 20000:
		if done[0]:
			break
		await get_tree().physics_frame
		var now := Time.get_ticks_usec()
		gaps.append((now - last) / 1000.0)
		last = now
		peak = maxi(peak, scene.fx.get_children().filter(func(c): return c is XDamagePopup).size())
	var frames := Engine.get_physics_frames() - f0
	var wall := (Time.get_ticks_usec() - w0) / 1000.0
	var d := 0
	for i in 5000:
		if not (scene.popups_pending() or scene._popups.values().any(func(l): return l.any(func(p): return is_instance_valid(p) and not p.is_queued_for_deletion()))):
			break
		await get_tree().physics_frame
		d += 1
	gaps.sort()
	var row := {"kind": "scene", "tag": tag, "troop": troop, "enemies": logic.enemies.size(), "skill": sid, "speed": speed, "anim": anim,
		"frames": frames, "frames_s": frames / 60.0, "wall_s": wall / 1000.0, "late_s": maxf(0.0, wall / 1000.0 - frames / 60.0), "drain_frames": d,
		"gap_max_ms": gaps[-1], "gap_p95_ms": gaps[int(gaps.size() * 0.95)], "over33": gaps.filter(func(x): return x > 33.4).size(), "popup_peak": peak}
	var st = holder[0]
	if st is XBattleStream:
		var sum := 0.0
		for pu in st.pull_usecs:
			sum += pu / 1000.0
		row.pull_sum_ms = sum + st.start_usec / 1000.0
		row.pull_max_ms = st.max_pull_usec / 1000.0
		row.merge(_count_logs(st.out))
		row.digest = _digest(st.out, logic)
	emit(row)
	scene.queue_free()
	for i in 3:
		await get_tree().physics_frame


func _t(n: int, f: Callable) -> float:
	var t0 := Time.get_ticks_usec()
	for i in n:
		f.call()
	return snappedf((Time.get_ticks_usec() - t0) / float(n), 0.1)


## 一段伤害各部分单价（µs）
func _micro(big: int) -> void:
	for pair in [[147, 10485], [147, 10075], [147, 10072], [1, 160], [2, 161]]:
		var s := _state(true, true, 0, {0: 3, 1: 1})
		var logic = _logic(big, s)
		var a: XActor = s.actor(pair[0])
		var sk := XDB.rec("Skills", pair[1])
		var e: XEnemy = logic.enemies[0]
		a.mp = a.mmp
		var rc: XResourceContext = logic._new_lifecycle_resources()
		rc.labels = {a: "a", e: "b"}
		logic._action_resources = rc
		var reg := XModuleRegistry.standard()
		var raw: float = logic._formula_raw(a, sk, e)
		var opt := {"critical": true, "vars": logic.vars(), "rawValue": raw, "random": logic._rule(), "battleRound": 1, "raceAction": true, "tianqi_logic": logic}
		var cap := []
		var row := {"kind": "micro", "tag": "%d:%d" % pair}
		row.formula = _t(50, func(): logic._formula_raw(a, sk, e))
		row.calc_outer = _t(50, func(): logic._calculate_damage(a, sk, e, true))
		row.calc = _t(50, func(): XDamage.calculate(sk, a, e, opt))
		row.preview = _t(50, func(): XDamage.calculate(sk, a, e, {"preview": true, "raceProbe": true, "vars": logic.vars()}))
		row.facts = _t(50, func(): reg.capture_facts(sk, a, e, opt, {}))
		row.f_cat = _t(50, func(): XCatDamageHooks.capture(sk, a, e, opt))
		row.f_actor = _t(50, func(): XActorDamageHooks.capture(sk, a, e, opt))
		row.f_race = _t(50, func(): XRaceBattle.capture(sk, a, e, opt))
		row.f_alien = _t(50, func(): XAlienBattle.capture(sk, a, e))
		var frozen = XModuleRegistry._context_copy({"item": sk}).item
		row.refreeze_item = _t(50, func(): XModuleRegistry.freeze(frozen))
		row.cmp_item = _t(50, func(): return frozen != sk)
		var facts := {"orbMultiplier": 1.0}
		facts.merge(reg.capture_facts(sk, a, e, opt, {}))
		row.copy_facts = _t(50, func(): XModuleRegistry.value_copy(facts))
		row.snap = _t(50, func(): XDamage._module_snapshot(a))
		row.copy_subj = _t(50, func(): XModuleRegistry.value_copy(XDamage._module_snapshot(a)))
		var c := XDamage.calculate(sk, a, e, opt)
		row.finish = _t(50, func(): XDamage.finish(c, sk, a, e, false))
		row.views2 = _t(50, func(): logic.views([e, a]))
		row.invoke = _t(30, func(): logic._invoke(a, sk, e))
		row.apply = _t(30, func(): logic.apply(a, sk, e))
		row.effects = _t(30, func():
			for eff in sk.effects:
				logic._effect(a, e, eff, {"skill": sk, "added": [], "removed": []}))
		row.states = e.state_ids.size()
		emit(row)


## 公式求值各部分单价（µs）
func _fmicro(big: int) -> void:
	for pair in [[147, 10485], [147, 10075], [1, 160]]:
		var s := _state(true, true, 0, {0: 3, 1: 1})
		var logic = _logic(big, s)
		var a: XActor = s.actor(pair[0])
		var sk := XDB.rec("Skills", pair[1])
		var e: XEnemy = logic.enemies[0]
		var vars = logic.vars()
		var program: Dictionary = sk.damage.get("formulaProgram", {})
		var row := {"kind": "fmicro", "tag": "%d:%d" % pair}
		row.eval = _t(50, func(): XDamage.eval_formula(sk, a, e, vars))
		row.guyu = _t(50, func(): XGuyu.formula(sk, a, e, true))
		row.atk1 = _t(50, func(): XTianqiSkills.attack1_applies(sk, a))
		row.push = _t(50, func():
			XAlienBattle.push_formula(sk, a, e, true)
			XAlienBattle.pop_formula())
		row.capture = _t(50, func(): XFormulaContext.capture(a, e, vars, {}, int(sk.id), program))
		var ctx := XFormulaContext.capture(a, e, vars, {}, int(sk.id), program)
		row.evaluate = _t(50, func(): XFormulaProgram.evaluate(program, ctx, int(sk.damage.type)))
		var v = XFormulaProgram.evaluate(program, ctx, int(sk.damage.type)).value
		row.balance = _t(50, func(): XImportedBalance.formula_value(v, a, sk))
		for nm in ["atk", "mat", "cri", "level"]:
			row["get_" + nm] = _t(50, func(): a.get(nm))
		row.mastery = _t(50, func(): a.skillMasteryLevel(int(sk.id)))
		row.has_state = _t(50, func(): a.is_state_affected(2739))
		row.row_a = _t(50, func(): XFormulaContext.row(a, int(sk.id), XFormulaContext._plans[program.source.sha256].a))
		row.row_b = _t(50, func(): XFormulaContext.row(e, int(sk.id), XFormulaContext._plans[program.source.sha256].b))
		row.vars_n = (vars as Array).size() if vars is Array else -1
		row.vars_nested = (vars as Array).filter(func(x): return x is Array or x is Dictionary).size() if vars is Array else -1
		row.detached_vars = _t(50, func(): XFormulaProgram._detached(vars))
		row.detached_ctx = _t(50, func(): XFormulaProgram._detached(ctx))
		row.hash_vars = _t(50, func(): (vars as Array).hash())
		row.objects = _t(20, func(): XDamage.objects(a))
		row.objects_n = XDamage.objects(a).size()
		row.objects_w = _t(20, func():
			XActor.read_begin()
			XDamage.objects(a)
			XActor.read_end())
		row.trait_objects = _t(20, func(): a.trait_objects())
		row.skills = _t(20, func(): a.skills())
		row.self_rates = _t(20, func(): XDamage._self_rates(a, false))
		row.objects_e = _t(20, func(): XDamage.objects(e))
		row.mixed = _t(20, func(): XDamage._mixed_weights(sk, a, e, vars))
		emit(row)


func _run() -> void:
	TestEnv.isolate("t813_feitian_race_lag", false)
	XTestMode.set_enabled(false)
	var big := _biggest_troop()
	var only := OS.get_environment("T813_ONLY")
	emit({"kind": "env", "big": big, "only": only})
	if only in ["", "all", "feitian"]:
		_feitian(big)
	if only in ["", "all", "micro"]:
		_micro(big)
	if only.begins_with("prof"):
		var sid := 10485 if only == "prof" else int(only.substr(4))
		var s := _state(true, true, 0, {0: 1} if OS.get_environment("T813_RACE") == "1" else {})
		_one("warm", big, s, s.actor(ACTOR_ID), XDB.rec("Skills", sid), 0, 1)
		var cls = XDamage
		cls.T8D.clear()
		_one("prof", big, s, s.actor(ACTOR_ID), XDB.rec("Skills", sid), 0, 1)
		var keys: Array = cls.T8D.keys()
		keys.sort_custom(func(x, y): return cls.T8D[x] > cls.T8D[y])
		for k in keys.slice(0, 70):
			print("P8 %8.1f %s" % [cls.T8D[k] / 1000.0, k])
	if only == "fmicro":
		_fmicro(big)
	if only in ["", "all", "race"]:
		_race(big)
	if only in ["", "all", "scene"]:
		for sid in [10485, 10075]:
			await _scene_case("单人4段单敌", 70, sid, false, false, 0, 0, {}, 4)
			await _scene_case("单人13段单敌", 70, sid, false, true, 0, 0, {}, 4)
			await _scene_case("满编13段8敌", big, sid, true, true, 0, 0, {}, 4)
			await _scene_case("满编高练度8敌", big, sid, true, true, 3, 10, {}, 4)
		await _scene_case("满编13段8敌·4倍速", big, 10485, true, true, 0, 0, {}, 1)
		await _scene_case("满编13段8敌·关动画", big, 10485, true, true, 0, 0, {}, 4, false)
		await _scene_case("满编13段8敌·妖魔队", big, 10485, true, true, 0, 0, {0: 3, 1: 1, 2: 1, 3: 3, 4: 3}, 4)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
