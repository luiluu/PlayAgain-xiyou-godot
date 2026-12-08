extends Node
## 【cc·T730·未经审查】奈叶补段合批对照专项（Kyo 12-06 卡顿；XNanoha.BATCH_EXTRA／LIGHT_EXTRA／POPUP_CAP）。
## 同种子、同一局面各跑三遍：
##   off＝三个开关全关（逐段、带快照、全弹，等于改前）；
##   batch＝合批＋不拍快照开、限量关：每一步行动后的全部结果必须和 off 逐项相同（含每个数字）；
##   all＝三个全开（出厂）：除补段数字只留前 95 个（连首段 96 个）外和 off 逐项相同。
## 每一步比：各敌生命／魔法／护盾／状态／阵亡、奈叶魔法与 _costmp、每条命中日志的伤害、补段数字、伤害记录（record_hp）、
## 结算日志里各接收者的生命实际变化合计、结果槽 hpDamage、适应次数与奈叶永久加成（队友共享击杀）、日志行数。
## 局面：全体 5705 打大血量（全合批）、打到半路死（死前合批＋倒下那下逐段＋死后合批）、带护盾（护盾在时逐段、破盾后合批）、
## 超 512 段（原版 ACS 快速结算）、单体 5709、多回合连放（轨迹）、天启篇不走合批、合批下数确实合并（只做一次扣血）。
const BIG_HP := 1e15
var results := []


func check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok and results.filter(func(r): return not r.passed).size() <= 20:
		print("FAIL ", name, " ", JSON.stringify(detail))
	return ok


func _ready() -> void:
	_run.call_deferred()


func _flags(batch: bool, light: bool, cap: bool) -> void:
	XNanoha.BATCH_EXTRA = batch
	XNanoha.LIGHT_EXTRA = light
	XNanoha.POPUP_CAP = cap


func _state(party: Array) -> XState:
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()
	var s := XState.new_game(int(XDB.plugin("Vitsuno_Difficulty").get("Init Difficulty ID", 2)), 1, [8])
	XState.current = s
	s.switches[2494] = true
	s.party.clear()
	s.battle_slots.clear()
	for id in party:
		s.actor(int(id)).change_level_mv(99)
		s.add_actor(int(id))
	for id in party:
		var a := s.actor(int(id))
		a.add_param(0, 1e12)
		a.param_mark_dirty()
		a.param_refresh()
		a.recover_all()
	return s


## 跑一个局面：setup.troop、party、hits（每次行动的段数）、skill、hp（各敌生命，"big" 或 [k, rem] 表示 每段值×k＋rem）、shield（[k] 每段值×k）、steps
func _play(setup: Dictionary, per_hit: Dictionary) -> Array:
	var s := _state(setup.get("party", [XNanoha.ACTOR]))
	var logic := XBattleLogic.new()
	logic.setup(int(setup.get("troop", 2)), s, XBattleRandom.create("0000000000000730"))
	for e in logic.enemies:
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] += BIG_HP
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()
	logic.troop_events()
	var n := s.actor(XNanoha.ACTOR)
	if setup.has("user_params"):
		var up: Dictionary = setup.user_params
		for k in up:
			n.add_param(int(k), float(up[k]))
		n.param_mark_dirty()
		n.param_refresh()
		n.recover_all()
	for sid in setup.get("user_states", []):
		n.add_state(int(sid))
	var hp_spec: Array = setup.get("hp", [])
	for i in logic.enemies.size():
		var e: XEnemy = logic.enemies[i]
		var v := float(per_hit.get(i, 0.0))
		if i < hp_spec.size() and hp_spec[i] is Array and v > 0.0:
			e.hp = v * float(hp_spec[i][0]) + float(hp_spec[i][1])
		elif i < hp_spec.size() and (hp_spec[i] is float or hp_spec[i] is int):
			var p2: Array = (e.data().params as Array).map(func(x): return float(x))
			p2[0] = float(hp_spec[i])
			e.zq_ref = {"p": p2, "k": 1.0}
			e.param_mark_dirty()
			e.param_refresh()
			e.recover_all()
		if setup.has("shield") and i < (setup.shield as Array).size() and v > 0.0:
			e.shield = v * float(setup.shield[i])
		if setup.has("ledger") and i < (setup.ledger as Array).size() and v > 0.0 and float(setup.ledger[i]) > 0.0:
			XShieldLedger.grant(e, "test_t730", v * float(setup.ledger[i]), 3)
		if setup.has("alien") and i < (setup.alien as Array).size() and str(setup.alien[i]) != "":
			e.alien = {"variant": str(setup.alien[i]), "boss": false, "shieldGranted": true, "mirrorRound": 0, "mirrorCharged": true, "plagueRound": 0, "drainRound": 0}
	var trace := []
	var skill := XDB.rec("Skills", int(setup.get("skill", 5705)))
	if setup.has("skill_patch"):
		skill = skill.duplicate(true)
		var sp: Dictionary = setup.skill_patch
		for k in sp:
			skill[k] = sp[k]
	var who: Array = setup.get("who", [XNanoha.ACTOR])
	for step in int(setup.get("steps", 1)):
		var actor := s.actor(int(who[step % who.size()]))
		if actor.actor_id == XNanoha.ACTOR:
			_set_mp(n, skill, int(setup.hits))
			var target: XEnemy = logic.enemies.filter(func(e): return e.is_alive()).front() if logic.enemies.any(func(e): return e.is_alive()) else logic.enemies[0]
			var logs := logic.act(n, skill, target)
			trace.append(_snap(logic, s, n, logs, int(skill.id)))
		else:
			var alive := logic.enemies.filter(func(e): return e.is_alive())
			if alive.is_empty():
				break
			var logs := logic.act(actor, XDB.rec("Skills", 1), alive[0])
			trace.append(_snap(logic, s, n, logs, 1))
	return trace


func _set_mp(n: XActor, skill: Dictionary, hits: int) -> void:
	var rate := float(skill.get("mpCostCurrentRate", 0.9))
	var per := float(skill.get("costHitPer", 2000))
	var mp := ceilf((hits + 0.5) * per / maxf(rate, 0.01))
	if n.mmp < mp:
		n.add_param(1, mp - n.mmp + 10.0)
		n.param_mark_dirty()
		n.param_refresh()
	n.mp = mp


func _snap(logic: XBattleLogic, s: XState, n: XActor, logs: Array, sid: int) -> Dictionary:
	var hits := []
	var journal_hp := {}
	var log_rows := 0
	for l in logs:
		log_rows += 1
		if not (l is Dictionary and l.has("target")):
			continue
		var i := logic.enemies.find(l.target)
		if int(l.get("skill", {}).get("id", 0)) == sid:
			hits.append({"t": i, "hp": float(l.get("hp", 0.0)), "extra": (l.get("extra", []) as Array).duplicate(),
				"record_hp": float(l.get("record_hp", 0.0)), "combo_hp": float(l.get("combo_hp", 0.0)), "missed": bool(l.get("missed", false))})
		for entry in l.get("effectJournal", []):
			if entry.get("resource") == "hp":
				var key := str(entry.get("receiver"))
				journal_hp[key] = float(journal_hp.get(key, 0.0)) + float(entry.get("actualDelta", 0.0))
	var row: Array = s.mv_param_plus.get(str(XNanoha.ACTOR), [0, 0])
	return {
		"enemies": logic.enemies.map(func(e): return {"hp": e.hp, "mp": e.mp, "shield": e.shield, "ledger": XShieldLedger.total(e), "dead": e.is_dead(),
			"states": (e.state_ids.duplicate() as Array), "hpDamage": float(e.runtime_result.get("hpDamage", 0.0)), "hpAffected": bool(e.runtime_result.get("hpAffected", false))}),
		"nanoha": {"mp": n.mp, "costmp": int(n.get_meta("costmp", 0)), "plus": [float(row[0]), float(row[1])],
			"adapt": (s.flags.get(XNanoha.ADAPT_FLAG, {}) as Dictionary).get(str(XNanoha.ACTOR))},
		"hits": hits, "journal_hp": journal_hp, "log_rows": log_rows}


## all 档的期望：off 的结果把补段数字截到前 95 个
func _capped(trace: Array) -> Array:
	var out: Array = trace.duplicate(true)
	for st in out:
		for h in st.hits:
			h.extra = (h.extra as Array).slice(0, XNanoha.ACS_VISIBLE - 1)
	return out


func _first_diff(a, b, path := "") -> String:
	if typeof(a) != typeof(b):
		return path + " type"
	if a is Dictionary:
		for k in a:
			if not b.has(k):
				return path + "/" + str(k) + " missing"
			var d := _first_diff(a[k], b[k], path + "/" + str(k))
			if d != "":
				return d
		return "" if a.size() == b.size() else path + " size"
	if a is Array:
		if a.size() != b.size():
			return path + " len %d vs %d" % [a.size(), b.size()]
		for i in a.size():
			var d := _first_diff(a[i], b[i], path + "[%d]" % i)
			if d != "":
				return d
		return ""
	return "" if a == b else path + " %s vs %s" % [str(a), str(b)]


## 三遍对照；per_hit 是先跑一遍取到的每个目标每段伤害（摆血量、护盾用）
func _case(name: String, setup: Dictionary) -> void:
	_flags(false, false, false)
	var probe := _play(setup.merged({"hp": [], "shield": [], "steps": 1, "who": [XNanoha.ACTOR]}, true), {})
	var per_hit := {}
	for h in probe[0].hits:
		per_hit[int(h.t)] = float(h.hp)
	_flags(false, false, false)
	var off := _play(setup, per_hit)
	_flags(true, true, false)
	var batch := _play(setup, per_hit)
	_flags(true, true, true)
	var all := _play(setup, per_hit)
	var d1 := _first_diff(off, batch)
	check(name + ".batch_same", d1 == "", d1)
	var d2 := _first_diff(_capped(off), all)
	check(name + ".all_same_but_cap", d2 == "", d2)
	var max_extra := 0
	for st in all:
		for h in st.hits:
			max_extra = maxi(max_extra, (h.extra as Array).size())
	check(name + ".cap", max_extra <= XNanoha.ACS_VISIBLE - 1, max_extra)
	if setup.has("expect"):
		var dead_any: bool = (off.back().enemies as Array).any(func(e): return bool(e.dead))
		var shield_any: bool = (off.front().enemies as Array).any(func(e): return float(e.shield) > 0.0) or setup.has("shield")
		match str(setup.expect):
			"kill":
				check(name + ".kills_happen", dead_any, off.back().enemies.map(func(e): return [e.hp, e.dead]))
			"alive":
				check(name + ".no_kill", not dead_any)
			"shield":
				check(name + ".shield_case", shield_any)
	_flags(true, true, true)


func _run() -> void:
	XTianqiBase.PHASE4 = false
	XTianqiSkills.MASTERY = false
	var t0 := Time.get_ticks_msec()
	_case("big3.511", {"troop": 2, "hits": 511, "hp": ["big", "big", "big"], "expect": "alive"})
	_case("mid_hp.511", {"troop": 2, "hits": 511, "hp": [1e10, 1e10, 1e10], "expect": "alive"})
	_case("huge_dummy.511", {"troop": 2, "hits": 511, "hp": [1e20, 1e20, 1e20], "expect": "alive"})
	_case("big3.64", {"troop": 2, "hits": 64, "expect": "alive"})
	_case("kill.mid", {"troop": 2, "hits": 300, "hp": [[37, 5], [1, 0], [299, 1]], "expect": "kill"})
	_case("kill.exact", {"troop": 2, "hits": 120, "hp": [[120, 0], [119, 0], [60, 0]], "expect": "kill"})
	_case("kill.first", {"troop": 2, "hits": 50, "hp": [[0, 1], [0, 1], [0, 1]], "expect": "kill"})
	_case("shield", {"troop": 2, "hits": 200, "shield": [3.5, 0.5, 50], "hp": ["big", [150, 3], "big"], "expect": "shield"})
	_case("ledger", {"troop": 2, "hits": 200, "ledger": [4.5, 0.0, 20.0], "hp": ["big", [80, 5], "big"]})
	_case("alien.mirror", {"troop": 2, "hits": 150, "alien": ["mirror", "", ""], "hp": ["big", [70, 2], "big"]})
	_case("acs.600", {"troop": 2, "hits": 600, "hp": [[700, 0], [100, 2], "big"]})
	_case("single.5709", {"troop": 2, "skill": 5709, "hits": 400, "hp": [[200, 7]]})
	_case("multi.steps", {"troop": 2, "hits": 90, "steps": 4, "hp": [[130, 3], [250, 9], "big"], "expect": "kill"})
	_case("big8.511", {"troop": 357, "hits": 511, "expect": "alive"})
	_case("team.share", {"troop": 2, "party": [1, XNanoha.ACTOR], "who": [XNanoha.ACTOR, 1], "hits": 80, "steps": 4, "hp": [[40, 1], [79, 2], [81, 0]], "expect": "kill"})
	_case("high_stat.511", {"troop": 2, "hits": 511, "user_params": {1: 99999999.0, 4: 99999999.0, 7: 99999999.0}, "hp": [1e20, 1e20, 1e20], "expect": "alive"})
	_case("reinc.511", {"troop": 2, "hits": 511, "user_states": [1460], "hp": ["big", "big", "big"], "expect": "alive"})
	_case("reinc.95", {"troop": 2, "hits": 95, "user_states": [1460], "hp": ["big", "big", "big"], "expect": "alive"})
	_case("reinc.600", {"troop": 2, "hits": 600, "user_states": [1461], "hp": ["big", "big", "big"], "expect": "alive"})
	_case("reinc.50", {"troop": 2, "hits": 50, "user_states": [1460], "hp": ["big", "big", "big"], "expect": "alive"})
	# T725：原版 5705 为 hitType=0（必中），不满足智识 1450 的 hitType in [1,2] 条件；改用 hitType=2 技能副本确保真触发智识附伤
	_case("erudition.511", {"troop": 2, "hits": 511, "user_states": [1450], "skill_patch": {"hitType": 2}, "hp": ["big", "big", "big"], "expect": "alive"})
	_merged_once()
	_high_stat_record_hp_rounding()
	_reinc_popup_total_96()
	_erudition_1450_executes()
	_acs_tail_light()
	_switches_independent()
	_tianqi_untouched()
	print("T730_BATCH_MS ", Time.get_ticks_msec() - t0)
	finish()


## 合批真的合并了：大血量 511 段，每个目标补段只做 1 次 gain（补段日志总条数 = 敌人数，且不带快照），关掉时每个目标 510 次（全带快照）
func _merged_once() -> void:
	for on in [false, true]:
		_flags(on, on, on)
		var s := _state([XNanoha.ACTOR])
		var logic := XBattleLogic.new()
		logic.setup(2, s, XBattleRandom.create("0000000000000730"))
		for e in logic.enemies:
			var p: Array = (e.data().params as Array).map(func(v): return float(v))
			p[0] += BIG_HP
			e.zq_ref = {"p": p, "k": 1.0}
			e.param_mark_dirty()
			e.param_refresh()
			e.recover_all()
		logic.troop_events()
		var n := s.actor(XNanoha.ACTOR)
		var skill := XDB.rec("Skills", 5705)
		_set_mp(n, skill, 511)
		var logs := logic.act(n, skill, logic.enemies[0])
		var light_hp := 0
		var full_hp := 0
		for l in logs:
			if not (l is Dictionary and l.has("target") and int(l.get("skill", {}).get("id", 0)) == 5705):
				continue
			for entry in l.get("effectJournal", []):
				if entry.get("resource") == "hp":
					if (entry.get("before") as Dictionary).is_empty() and (entry.get("after") as Dictionary).is_empty():
						light_hp += 1
					else:
						full_hp += 1
		var ne := logic.enemies.size()
		if on:
			# 每敌 1 次首段（有快照）＋ 1 次合批补段（无快照）
			check("merged_once.on", light_hp == ne and full_hp == ne, [light_hp, full_hp, ne])
		else:
			# 每敌 1 次首段 ＋ 510 次逐段补段，全部有快照
			check("merged_once.off", light_hp == 0 and full_hp == ne * 511, [light_hp, full_hp, ne * 511])
	_flags(true, true, true)


## P2-1（R1）：高属性 511 段 record_hp 按逐段顺序累加，浮点舍入与逐段逐位一致（验证单次乘段数确有舍入差，但合批逐位相等）
func _high_stat_record_hp_rounding() -> void:
	var setup := {"troop": 2, "hits": 511, "user_params": {1: 99999999.0, 4: 99999999.0, 7: 99999999.0}, "hp": [1e20, 1e20, 1e20]}
	_flags(false, false, false)
	var off := _play(setup, {})
	_flags(true, true, false)
	var batch := _play(setup, {})
	_flags(true, true, true)
	var all := _play(setup, {})
	var any_mul_diff := false
	var all_exact := true
	var detail := []
	for i in off[0].hits.size():
		var h_off: Dictionary = off[0].hits[i]
		var h_batch: Dictionary = batch[0].hits[i]
		var h_all: Dictionary = all[0].hits[i]
		var per := floorf(float(h_off.hp))
		var mul_total := per * 510.0 + per
		if mul_total != float(h_off.record_hp):
			any_mul_diff = true
		if float(h_batch.record_hp) != float(h_off.record_hp) or float(h_all.record_hp) != float(h_off.record_hp):
			all_exact = false
		detail.append({"t": h_off.t, "per": per, "off": h_off.record_hp, "batch": h_batch.record_hp, "all": h_all.record_hp, "mul": mul_total})
	check("high_stat.511.rounding_triggered", any_mul_diff, detail)
	check("high_stat.511.record_hp_bitwise", all_exact, detail)
	_flags(true, true, true)


## P2-2（R1）：带轮回难度附伤（1460/1461）时，后置 HP 数字计入每目标 96 个总显示额度（首段 1＋extra 95），附伤扣血与统计不受影响
func _reinc_popup_total_96() -> void:
	var setup511 := {"troop": 2, "hits": 511, "user_states": [1460], "hp": ["big", "big", "big"]}
	var setup_plain := {"troop": 2, "hits": 511, "hp": ["big", "big", "big"]}
	_flags(false, false, false)
	var off511 := _play(setup511, {})
	_flags(true, true, true)
	var all511 := _play(setup511, {})
	var plain511 := _play(setup_plain, {})
	var h_off: Dictionary = off511[0].hits[0]
	var h_all: Dictionary = all511[0].hits[0]
	var h_plain: Dictionary = plain511[0].hits[0]
	check("reinc.511.off_has_2_true_dmg", (h_off.extra as Array).size() == 512, (h_off.extra as Array).size())
	check("reinc.511.all_total_96", 1 + (h_all.extra as Array).size() == XNanoha.ACS_VISIBLE, 1 + (h_all.extra as Array).size())
	check("reinc.511.true_dmg_still_applied", float(all511[0].enemies[0].hp) < float(plain511[0].enemies[0].hp) and float(h_all.record_hp) == float(h_off.record_hp) and float(h_all.record_hp) > float(h_plain.record_hp),
		[all511[0].enemies[0].hp, plain511[0].enemies[0].hp, h_all.record_hp, h_off.record_hp, h_plain.record_hp])
	# 95 段（首段 1＋补段 94）＋ 轮回 2 笔真伤：只留第 1 笔真伤显示，第 2 笔真伤照扣不显，总计正好 96 个
	var setup95 := {"troop": 2, "hits": 95, "user_states": [1460], "hp": ["big", "big", "big"]}
	_flags(false, false, false)
	var off95 := _play(setup95, {})
	_flags(true, true, true)
	var all95 := _play(setup95, {})
	var ex_off95: Array = off95[0].hits[0].extra
	var ex_all95: Array = all95[0].hits[0].extra
	check("reinc.95.boundary_96", ex_off95.size() == 96 and ex_all95.size() == 95 and ex_all95[94] == ex_off95[94] and float(all95[0].hits[0].record_hp) == float(off95[0].hits[0].record_hp),
		[ex_off95.size(), ex_all95.size(), ex_all95[94], ex_off95[94]])
	_flags(true, true, true)


## T725：智识 1450（hitType=2 技能副本）真触发附伤，补段＋智识共用每目标 96 个显示额度且附伤扣血与统计完整生效
func _erudition_1450_executes() -> void:
	var setup511 := {"troop": 2, "hits": 511, "user_states": [1450], "skill_patch": {"hitType": 2}, "hp": ["big", "big", "big"]}
	var setup_plain := {"troop": 2, "hits": 511, "skill_patch": {"hitType": 2}, "hp": ["big", "big", "big"]}
	_flags(false, false, false)
	var off511 := _play(setup511, {})
	_flags(true, true, true)
	var all511 := _play(setup511, {})
	var plain511 := _play(setup_plain, {})
	var h_off: Dictionary = off511[0].hits[0]
	var h_all: Dictionary = all511[0].hits[0]
	var h_plain: Dictionary = plain511[0].hits[0]
	var off_extra_n := (h_off.extra as Array).size()
	var plain_extra_n := (h_plain.extra as Array).size()
	# 511 段（首段 1＋补段 510）＋智识 1450 追加段（floor(mmp/150000) >= 7）
	check("erudition.511.extra_executed", off_extra_n > 510 and off_extra_n > plain_extra_n, [off_extra_n, plain_extra_n])
	check("erudition.511.all_total_96", 1 + (h_all.extra as Array).size() == XNanoha.ACS_VISIBLE, 1 + (h_all.extra as Array).size())
	check("erudition.511.dmg_still_applied", float(all511[0].enemies[0].hp) < float(plain511[0].enemies[0].hp) and float(h_all.record_hp) == float(h_off.record_hp) and float(h_all.record_hp) > float(h_plain.record_hp),
		[all511[0].enemies[0].hp, plain511[0].enemies[0].hp, h_all.record_hp, h_off.record_hp, h_plain.record_hp])
	_flags(true, true, true)


## P3-1（R1）：超 512 段原版 ACS 快速结算尾段 gain 也在 ctx.light 保护下不拍快照，且尾段之后正确恢复（后续 establish 真伤照常拍快照）
func _acs_tail_light() -> void:
	for with_reinc in [false, true]:
		_flags(true, true, true)
		var s := _state([XNanoha.ACTOR])
		var logic := XBattleLogic.new()
		logic.setup(2, s, XBattleRandom.create("0000000000000730"))
		for e in logic.enemies:
			var p: Array = (e.data().params as Array).map(func(v): return float(v))
			p[0] += BIG_HP
			e.zq_ref = {"p": p, "k": 1.0}
			e.param_mark_dirty()
			e.param_refresh()
			e.recover_all()
		logic.troop_events()
		var n := s.actor(XNanoha.ACTOR)
		if with_reinc:
			n.add_state(1460)
		var skill := XDB.rec("Skills", 5705)
		_set_mp(n, skill, 600)
		var logs := logic.act(n, skill, logic.enemies[0])
		var light_hp := 0
		var full_hp := 0
		for l in logs:
			if not (l is Dictionary and l.has("target") and int(l.get("skill", {}).get("id", 0)) == 5705):
				continue
			for entry in l.get("effectJournal", []):
				if entry.get("resource") == "hp":
					if (entry.get("before") as Dictionary).is_empty() and (entry.get("after") as Dictionary).is_empty():
						light_hp += 1
					else:
						full_hp += 1
		var ne := logic.enemies.size()
		# 每敌：首段 1（有快照）＋合批补段 1（无快照）＋ACS 尾段 1（无快照）＋（若有 1460 则 establish 2 笔真伤有快照）
		var want_full := ne * (3 if with_reinc else 1)
		var tag := "acs_tail_light.reinc" if with_reinc else "acs_tail_light.plain"
		check(tag, light_hp == ne * 2 and full_hp == want_full, [light_hp, full_hp, ne * 2, want_full])
	_flags(true, true, true)


## 三个开关独立可回退：只开 A1（不拍快照但逐段）、只开 A3（合批但带快照）、只开 B1（逐段但弹字限量）
func _switches_independent() -> void:
	var setup := {"troop": 2, "hits": 160, "hp": ["big", [60, 3], "big"]}
	_flags(false, false, false)
	var probe := _play(setup.merged({"hp": []}, true), {})
	var per_hit := {}
	for h in probe[0].hits:
		per_hit[int(h.t)] = float(h.hp)
	_flags(false, false, false)
	var off := _play(setup, per_hit)
	_flags(false, true, false)
	var light_only := _play(setup, per_hit)
	check("switch.light_only.same", _first_diff(off, light_only) == "", _first_diff(off, light_only))
	_flags(true, false, false)
	var batch_only := _play(setup, per_hit)
	check("switch.batch_only.same", _first_diff(off, batch_only) == "", _first_diff(off, batch_only))
	_flags(false, false, true)
	var cap_only := _play(setup, per_hit)
	check("switch.cap_only.same", _first_diff(_capped(off), cap_only) == "", _first_diff(_capped(off), cap_only))
	# 确认 A1 单独开时 journal 确实是逐段条数但无快照；A3 单独开时 journal 条数合批且带快照
	for mode in ["light_only", "batch_only"]:
		_flags(mode == "batch_only", mode == "light_only", false)
		var s := _state([XNanoha.ACTOR])
		var logic := XBattleLogic.new()
		logic.setup(2, s, XBattleRandom.create("0000000000000730"))
		for e in logic.enemies:
			var p: Array = (e.data().params as Array).map(func(v): return float(v))
			p[0] += BIG_HP
			e.zq_ref = {"p": p, "k": 1.0}
			e.param_mark_dirty()
			e.param_refresh()
			e.recover_all()
		logic.troop_events()
		var n := s.actor(XNanoha.ACTOR)
		var skill := XDB.rec("Skills", 5705)
		_set_mp(n, skill, 160)
		var logs := logic.act(n, skill, logic.enemies[0])
		var light_hp := 0
		var full_hp := 0
		for l in logs:
			if l is Dictionary and l.has("target") and int(l.get("skill", {}).get("id", 0)) == 5705:
				for entry in l.get("effectJournal", []):
					if entry.get("resource") == "hp":
						if (entry.get("before") as Dictionary).is_empty():
							light_hp += 1
						else:
							full_hp += 1
		var ne := logic.enemies.size()
		if mode == "light_only":
			check("switch.light_only.journal", light_hp == ne * 159 and full_hp == ne, [light_hp, full_hp])
		else:
			check("switch.batch_only.journal", light_hp == 0 and full_hp == ne * 2, [light_hp, full_hp])
	_flags(true, true, true)


## 天启篇：奈叶补段已关（postDamageCostRepeat=false），A1／A3／B1 也全只在西游档生效；验正常天启篇放 5705 无补段且合批守卫拒走
func _tianqi_untouched() -> void:
	_flags(true, true, true)
	XTianqiBase.PHASE4 = true
	XTianqiSkills.MASTERY = true
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()
	var s := XTianqi.start_new_game(3, "jiusi", [XNanoha.ACTOR])
	XTianqi.take_pending()
	XTianqi._joining = true
	s.add_actor(XNanoha.ACTOR)
	XTianqi._joining = false
	s.map_id = 4
	if not s.battle_slots.has(XNanoha.ACTOR) and s.battle_slots.size() > 0:
		s.battle_slots[0] = XNanoha.ACTOR
	XState.current = s
	s.switches[2494] = true
	var n := s.actor(XNanoha.ACTOR)
	n.change_level_mv(99)
	n.recover_all()
	var logic := XBattleLogic.new()
	logic.setup(2, s, XBattleRandom.create("0000000000000730"))
	logic.troop_events()
	var skill := XDB.rec("Skills", 5705)
	n.mp = n.mmp
	var logs := logic.act(n, skill, logic.enemies[0])
	var non_erosion_extra := 0
	var light_hp := 0
	for l in logs:
		if l is Dictionary:
			var ex: Array = l.get("extra", [])
			var erosion := 1 if l.has("space_erosion") else 0
			non_erosion_extra += maxi(0, ex.size() - erosion)
			for entry in l.get("effectJournal", []):
				if entry.get("resource") == "hp" and (entry.get("before") as Dictionary).is_empty():
					light_hp += 1
	var guard_zero: bool = int(XNanoha._batch_plan(logic, logic._new_lifecycle_resources(), logic.enemies[0], 100.0, 50)[0]) == 0
	check("tianqi.no_extra", not bool(skill.get("postDamageCostRepeat", false)) and non_erosion_extra == 0 and light_hp == 0 and guard_zero and logic.state != null and XTianqi.active(logic.state),
		[skill.get("postDamageCostRepeat"), non_erosion_extra, light_hp, guard_zero, logs.size()])
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()


func finish() -> void:
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size(), "results": results}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
