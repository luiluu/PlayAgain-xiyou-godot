extends Node
## 【cc·T944】D273 每回合 5% 封顶不再点名状态：首领身上的持续伤害里，按受者生命算的那一份全部进同一份预算（XExtDot.life_share、XTianqiCombat.cap_extdot）。
## 一、认得准：全表带持续伤害的状态逐条对「按受者生命算的占比」（常数换算＝1、污染者＝1、猛击之伤等混合在 0～1 之间、按面板算的＝0、自己给自己挂的骨毒按自己生命算）；
## 二、长矛 54、小刀 35、污染者 95、撕裂 164：守层者、变身后、副本首领、骑士、七首之龙都 ≤5%，小怪、我方照扣；
## 三、混合公式只夹生命那一份；四、层数持续伤害（骨毒、火痕、霸道真气、亲母缠绕）不变弱，也不占预算；元素灼烧照跳；
## 五、三人不同毒＋灼伤同挂：按状态先后花、总数到顶，记录归属不变；六、护盾、击破减半、不致死、反射、变身换血；七、西游档同种子零变化。

const F28 := 464
const F30 := 466
const DUNGEON := 422
const MOB := 1
const BURN5 := [17, 18, 19, 20, 21]
## 全表里按受者生命算的：整条换算的常数（毒、出血、火海、怨毒……）＋污染者。写死名单防漏认：转换表多一条、少一条都会红
const WHOLE := [33, 35, 48, 54, 69, 70, 84, 89, 90, 91, 93, 95, 132, 135, 164, 176, 177, 181, 243, 261, 286, 347, 365, 473, 474]
const MIXED := [43, 643, 644]
const PANEL := [487]

var results: Array = []
var _s: XState


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _state(tianqi: bool, key := "jianxian") -> XState:
	var s: XState
	if tianqi:
		var lineup := [1, 2, 8, 9, 10]
		s = XTianqi.start_new_game(3, key, lineup)
		XTianqi.take_pending()
		for id in lineup:
			XTianqi._joining = true
			s.add_actor(int(id))
			XTianqi._joining = false
	else:
		s = XState.new_game(3, 1, [8, 9, 10])
	var legacy := XTianqi.legacy_of(key) if tianqi else 3
	for i in range(1, 9):
		s.flags["DCultyL%d" % i] = i == legacy
	s.map_id = 4
	XState.current = s
	return s


func _battle(troop: int, s: XState = null) -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(troop, s if s != null else _s, XBattleRandom.create("t944"))
	return lg


## 挂状态并写来源。src 为空＝没有施加者记录
func _hang(e: XBattler, ids: Array, src: XBattler = null) -> void:
	for sid in ids:
		if not e.state_ids.has(int(sid)):
			e.state_ids.append(int(sid))
		if src != null:
			e.state_origins[int(sid)] = weakref(src)
		XActor.state_touch(int(sid))
	e.param_mark_dirty()


func _clear(e: XBattler, ids: Array) -> void:
	for sid in ids:
		e.state_ids.erase(int(sid))
		e.state_origins.erase(int(sid))
	e.param_mark_dirty()


## 只跑持续伤害这一步，返回扣血；随机从同一处起
func _tick(lg: XBattleLogic, e: XBattler, logs: Array = [], hp := -1.0) -> float:
	lg.random = XBattleRandom.create("t944tick")
	if e.state_ids.has(1):  # 上一跳打死的先拉起来
		e.remove_state(1)
	e.hp = float(e.mhp) if hp < 0.0 else hp
	var h := float(e.hp)
	XExtDot.tick(lg, e, logs)
	return h - float(e.hp)


func _budget(e: XEnemy) -> float:
	return floorf(float(e.mhp) * 0.05)


func _capped_off(f: Callable):
	XTianqiCombat.BOSS_NEG_HRG_CAP = false
	var r = f.call()
	XTianqiCombat.BOSS_NEG_HRG_CAP = true
	return r


func _share(lg: XBattleLogic, e: XBattler, a: XBattler, sid: int) -> float:
	var d: Dictionary = XDB.rec("States", sid).dot
	var p := XTianqiBase.dot_program(sid, d.program, e)
	var ctx := XFormulaContext.capture(a, e, lg.vars(), {}, 0, p)
	for k in ["atk", "mat"]:  # 施加者面板拉高，混合公式的面板那一份才大于 0
		if ctx.a.properties.has(k) and not is_same(a, e):
			ctx.a.properties[k] = 1e6
	var out := XFormulaProgram.evaluate(p, ctx, 1)
	return XExtDot.life_share(sid, p, ctx, float(out.value), is_same(a, e))


func _run() -> void:
	_check("switch.default_on", XTianqiCombat.BOSS_NEG_HRG_CAP == true, XTianqiCombat.BOSS_NEG_HRG_CAP)  # 要在任何赋值之前
	XMessageBox.auto = true
	MVInterpreter.fixed_random = 0.5
	XEnemy.force_roll = 100.0
	XTianqiCombat.BOSS_NEG_HRG_CAP = true
	_s = _state(true)
	_recognize()
	_single()
	_mixed()
	_panel()
	_together()
	_edges()
	_audit()
	_xiyou()
	XTianqiCombat.BOSS_NEG_HRG_CAP = true
	XEnemy.force_roll = -1.0
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _recognize() -> void:
	var lg := _battle(F28)
	var e: XEnemy = lg.enemies[0]
	var a: XActor = lg.actors[0]
	var whole := []
	var mixed := []
	var panel := []
	for sid in XDB.table("States").size():
		var d = XDB.rec("States", sid).get("dot")
		if not d is Dictionary or bool(d.get("healing", false)) or str(d.get("kind", "")) != "formula":
			continue
		var v := _share(lg, e, a, sid)
		if v >= 1.0:
			whole.append(sid)
		elif v > 0.0:
			mixed.append(sid)
		else:
			panel.append(sid)
	_check("share.whole", whole == WHOLE, whole)
	_check("share.mixed", mixed == MIXED, mixed)
	_check("share.panel", panel == PANEL, panel)
	# 骨毒 487 读施加者生命：别人挂的不算；自己给自己挂的（反射、没有来源）按自己生命算的那一份要算
	var own := _share(lg, e, e, 487)
	_check("share.self_origin_life", own > 0.5 and own <= 1.0, own)


func _single() -> void:
	var a: XActor
	for row in [["f28", F28, 0], ["f30", F30, 0], ["f30_transform", F30, 538], ["dungeon", DUNGEON, 0],
			["abyss2", 720, 0, 840], ["goert1", 345, 0, 385], ["goert2", 349, 0, 390], ["guild", 669, 0, 753], ["low", 20, 0, 19], ["standin", 761, 0, 886]]:  # 第四格＝打哪只
		var lg := _battle(int(row[1]))
		a = lg.actors[0]
		if int(row[2]) > 0:
			lg.enemy_transform(0, int(row[2]))
		var e: XEnemy = lg.enemies[0]
		if row.size() > 3:
			e = lg.enemies.filter(func(x): return x.enemy_id == int(row[3]))[0]
		var b := _budget(e)
		_check("%s.is_boss" % row[0], XTianqiCombat.is_neg_hrg_boss(e), e.enemy_id)
		for sid in [54, 164]:  # 长矛 29%、撕裂 43%：到顶
			_hang(e, [sid], a)
			var v := _tick(lg, e)
			var off = _capped_off(func(): return _tick(lg, e))
			print("DOT %s %s(%d) 状态 %d 改前 %.2f%% 改后 %.2f%%" % [row[0], e.display_name(), e.enemy_id, sid, off / float(e.mhp) * 100.0, v / float(e.mhp) * 100.0])
			_check("%s.state_%d_capped" % [row[0], sid], is_equal_approx(v, b) and off > b * 3.0, [v, off, b])
			_clear(e, [sid])
		_hang(e, [35], a)  # 小刀 4%±20%：没到顶不放大，到顶不超
		var k := _tick(lg, e)
		var k_off = _capped_off(func(): return _tick(lg, e))
		_check("%s.knife_same_under_cap" % row[0], is_equal_approx(k, minf(k_off, b)) and k > b * 0.6, [k, k_off, b])
		_clear(e, [35])
		_hang(e, [95], a)  # 污染者 3%±20%
		var p := _tick(lg, e)
		var p_off = _capped_off(func(): return _tick(lg, e))
		_check("%s.polluter_same_under_cap" % row[0], is_equal_approx(p, p_off) and p <= b, [p, p_off, b])
		_check("%s.polluter_in_budget" % row[0], is_equal_approx(XTianqiCombat.dot_budget_used(e), 0.0) or is_equal_approx(XTianqiCombat.dot_budget_used(e), p), XTianqiCombat.dot_budget_used(e))
		_clear(e, [95])
	# 四骑士本体（真敌群）；鸿钧、七印首领、七首之龙只核认不认（敌群要跑整条流程，这里换标记）
	for ln in ["war", "famine", "death", "plague"]:
		XTianqiHorsemen.prepare(ln, _s, "body")
		var lgk := _battle(int(XTianqiLine.data(ln).shell_troop))
		var kn: XEnemy = null
		for x in lgk.enemies:
			if kn == null and x.is_alive() and not x.hidden and XTianqiCombat.is_neg_hrg_boss(x):
				kn = x
		if kn == null:
			_check("knight.%s_found" % ln, false, null)
			continue
		_hang(kn, [54], lgk.actors[0])
		var v2 := _tick(lgk, kn)
		_check("knight.%s_capped" % ln, not kn.horseman.is_empty() and is_equal_approx(v2, _budget(kn)), [v2, _budget(kn), kn.display_name()])
		lgk.end_battle(1)
	var lgt := _battle(MOB)
	var probe: XEnemy = lgt.enemies[0]
	_check("mark.none", not XTianqiCombat.is_neg_hrg_boss(probe), null)
	var params: Array = probe.data().get("params", [])
	for mark in [{"_ref": "dragon"}, {"_qiyin_boss": true}, {"_ref": "hongjun"}]:
		var rec := {"params": params}
		rec.merge(mark)
		probe.horseman = {"rec": rec}
		_check("mark.%s" % str(mark), XTianqiCombat.boss_dot_budget(probe) >= 0.0, null)
	probe.horseman = {}
	# 小怪不封；怪打我方不改
	var lm := _battle(MOB)
	var mob: XEnemy = lm.enemies[0]
	_hang(mob, [54], lm.actors[0])
	var m := _tick(lm, mob)
	_check("mob.not_capped", m > float(mob.mhp) * 0.2 and is_equal_approx(m, _capped_off(func(): return _tick(lm, mob))), [m, mob.mhp])
	var me: XActor = lm.actors[1]
	_hang(me, [54], mob)
	var w := _tick(lm, me)
	_check("actor.not_capped", w > float(me.mhp) * 0.2 and is_equal_approx(w, _capped_off(func(): return _tick(lm, me))), [w, me.mhp])


func _mixed() -> void:
	# 猛击之伤：受者 15% 生命＋物攻×7−双倍物防；奇怪的治疗 643、奇怪的复活 644：受者 15% 生命＋魔攻×2／×5。
	# 施加者面板拉高，只有生命那一份被夹。这三条都先过一次抗性，抗性高的首领（哮天犬）生命那一份本来就不到 5%，照跳；每条至少有一只真的被夹到
	for sid in MIXED:
		var hit := 0
		for target in [[F28, 0], [720, 1], [20, 0], [669, 0]]:
			var lg := _battle(int(target[0]))
			var e: XEnemy = lg.enemies[int(target[1])]
			var a: XActor = lg.actors[0]
			var big := [0.0]
			XExtDot.test_hooks = {"context": func(ctx: Dictionary, _a, _b, s: int) -> void:
				if s == sid:
					ctx.a.properties["atk" if sid == 43 else "mat"] = big[0]}
			var name := "mixed.%d.%d" % [sid, e.enemy_id]
			_hang(e, [sid], a)
			if sid != 43:  # 面板是 0：只剩生命那一份，到顶
				var lone: float = _capped_off(func(): return _tick(lg, e))
				_check(name + ".life_only", lone > 0.0 and is_equal_approx(_tick(lg, e), minf(lone, _budget(e))), [_tick(lg, e), lone, _budget(e)])
			big[0] = float(e.mhp) * 0.03  # 别一跳打死：打死会清状态，后一跳就没得比
			var on := _tick(lg, e)
			var off = _capped_off(func(): return _tick(lg, e))
			var life := floorf(float(e.mhp) * 0.15)
			var full: float = maxf(0.0, life + big[0] * 7.0 - float(e.def) * 2.0) if sid == 43 else life + big[0] * (2.0 if sid == 643 else 5.0)
			var m := XTianqiNoX6.actor_direct_mult(a, e)  # T996：只有面板那一份跟怪折过的血量走
			var share := life / (life + (full - life) * m)
			var want: float = off - maxf(0.0, ceilf(off * share - 1e-6) - _budget(e))
			hit += int(on < off and on > _budget(e))
			_check(name + ".only_life_part_capped", on > 0.0 and absf(on - want) <= maxf(1.0, want * 1e-6), [on, want, off, share, _budget(e)])
			_clear(e, [sid])
		_check("mixed.%d.really_capped" % sid, hit > 0, hit)
	XExtDot.test_hooks = {}


func _panel() -> void:
	var lg := _battle(F28)
	var e: XEnemy = lg.enemies[0]
	var a: XActor = lg.actors[0]
	# 面板型单挂、和长矛同挂、关掉封顶：数一样（不占预算、不变弱）
	for sid in [106, 502, 732, 1819, 1386]:
		if str(XDB.rec("States", sid).get("dot", {}).get("kind", "")) != "tianqi":
			_check("panel.%d_is_stat_dot" % sid, false, XDB.rec("States", sid).get("dot"))
			continue
		_hang(e, [sid], a)
		var alone := _tick(lg, e)
		var off = _capped_off(func(): return _tick(lg, e))
		_hang(e, [54], a)
		var logs := []
		_tick(lg, e, logs)
		var row: Array = logs.filter(func(l): return int(l.get("state", 0)) == sid)
		_check("panel.%d_unchanged" % sid, alone > 0.0 and is_equal_approx(alone, off) and row.size() == 1 and is_equal_approx(float(row[0].hp), alone), [alone, off, row.size()])
		_clear(e, [sid, 54])
	# 元素灼烧：长矛先把预算花光，灼烧那一跳照旧
	var ticks := []
	for with_poison in [false, true]:
		var lb := _battle(F28)
		var eb: XEnemy = lb.enemies[0]
		eb.hp = eb.mhp
		var un: Dictionary = XTianqiElementEffects._unit(XTianqiElementEffects._fx(lb), eb)
		un.dot["burn"] = XTianqiElementEffects.dot_record(eb, float(eb.mhp) * 0.03, lb.actors[0], 2)
		_hang(eb, [int(XTianqiElementEffects.KEY_STATE.burn)], lb.actors[0])
		if with_poison:
			_hang(eb, [54], lb.actors[0])
		XExtDot.tick(lb, eb, [])
		var h := float(eb.hp)
		XTianqiElementEffects.tick_dot(lb, eb, [])
		ticks.append(h - float(eb.hp))
	_check("panel.element_burn_unchanged", ticks[0] > 0.0 and is_equal_approx(ticks[0], ticks[1]), ticks)


func _together() -> void:
	# 三个人各挂一种（污染者 3%、小刀 4%、长矛 29%）再叠灼伤 I～V
	var lg := _battle(F28)
	var e: XEnemy = lg.enemies[0]
	var src := {95: lg.actors[0], 35: lg.actors[1], 54: lg.actors[2]}
	for sid in src:
		_hang(e, [sid], src[sid])
	_hang(e, BURN5, lg.actors[3] if lg.actors.size() > 3 else lg.actors[0])
	var order: Array = e.states().filter(func(st): return src.has(int(st.id))).map(func(st): return int(st.id))
	var off_logs := []
	_capped_off(func(): return _tick(lg, e, off_logs))
	var logs := []
	var lost := _tick(lg, e, logs)
	var left := _budget(e)
	var want := []
	var got := []
	for sid in order:
		var raw := float(off_logs.filter(func(l): return int(l.state) == sid)[0].hp)
		var take := minf(raw, left)
		left -= take
		if take > 0.0:
			want.append([sid, take])
	for l in logs:
		got.append([int(l.state), float(l.hp)])
	_check("three.order_and_split", got == want and got.size() >= 2, [order, got, want])
	_check("three.total_is_budget", is_equal_approx(lost, _budget(e)), [lost, _budget(e)])
	_check("three.sources_kept", src.keys().all(func(sid): return is_same(e.state_origins[sid].get_ref(), src[sid])), null)
	var h := float(e.hp)
	lg._regenerate(e, [])
	_check("three.burn_gets_nothing_left", is_equal_approx(float(e.hp), h), [h, e.hp])
	# 只挂污染者＋灼伤：剩下的预算给灼伤，合计正好 5%
	_clear(e, [35, 54])
	var p := _tick(lg, e)
	h = float(e.hp)
	lg._regenerate(e, [])
	_check("three.leftover_to_regen", p < _budget(e) and absf(p + h - float(e.hp) - _budget(e)) <= 1.0, [p, h - float(e.hp), _budget(e)])
	# 每回合重新算：下一回合又有完整预算
	_hang(e, [54], lg.actors[2])
	_check("three.budget_resets_next_turn", is_equal_approx(_tick(lg, e), _budget(e)), null)


func _edges() -> void:
	var a: XActor
	# 护盾：先夹再吸盾，盾够厚一滴不掉、盾只少预算那么多
	var lg := _battle(F28)
	var e: XEnemy = lg.enemies[0]
	a = lg.actors[0]
	_hang(e, [54], a)
	e.shield = _budget(e) * 3.0
	var lost := _tick(lg, e)
	_check("shield.absorbs_capped", lost == 0.0 and is_equal_approx(e.shield, _budget(e) * 2.0), [lost, e.shield, _budget(e)])
	# 护盾击破：剩下的照原规则减半
	e.shield = floorf(_budget(e) * 0.4)
	var sh := float(e.shield)
	lost = _tick(lg, e)
	var pass_rate := 1.0 - e._shield_param("damageReduction", "0.5")
	_check("shield.break_halves_rest", absf(lost - floorf((_budget(e) - sh) * pass_rate)) <= 1.0, [lost, sh, _budget(e)])
	e.shield = 0.0
	# 减伤：持续伤害原本就不吃受伤倍率，封顶后也一样
	var plain := _tick(lg, e)
	var guard := e.guarding
	e.guarding = true
	_check("reduction.same_as_before", is_equal_approx(_tick(lg, e), plain), plain)
	e.guarding = guard
	# 致死：持续伤害能打死（原规则），负再生不能
	lost = _tick(lg, e, [], 1.0)
	_check("lethal.extdot_kills", e.is_dead() and lost == 1.0, [lost, e.hp])
	var l2 := _battle(F28)
	var e2: XEnemy = l2.enemies[0]
	_hang(e2, BURN5, l2.actors[0])
	e2.hp = 2.0
	l2._regenerate(e2, [])
	_check("lethal.regen_leaves_one", e2.is_alive() and e2.hp == 1.0, e2.hp)
	# 反射：首领自己的毒弹回自己（来源是自己）；没有来源记录的也封
	var l3 := _battle(F28)
	var e3: XEnemy = l3.enemies[0]
	for sid in [261, 54, 177, 487]:
		_hang(e3, [sid], e3)
		var v := _tick(l3, e3)
		var used3 := XTianqiCombat.dot_budget_used(e3)  # 骨毒 487 另有自己敏捷、幸运那一份，照跳
		var off = _capped_off(func(): return _tick(l3, e3))
		_check("reflect.%d_capped" % sid, (v <= _budget(e3) or sid == 487) and off > v and is_equal_approx(used3, _budget(e3)), [v, off, _budget(e3)])
		_clear(e3, [sid])
	_hang(e3, [54])
	_check("reflect.no_origin_capped", is_equal_approx(_tick(l3, e3), _budget(e3)), null)
	# 变身换血：预算跟结算那一刻的最大生命走，上一回合的账不带过来
	var l4 := _battle(F30)
	_hang(l4.enemies[0], [54], l4.actors[0])
	var before := _budget(l4.enemies[0])
	_check("transform.before", is_equal_approx(_tick(l4, l4.enemies[0]), before), before)
	l4.enemy_transform(0, 538)
	var e4: XEnemy = l4.enemies[0]
	_hang(e4, [54], l4.actors[0])
	_check("transform.after_uses_new_mhp", is_equal_approx(_tick(l4, e4), _budget(e4)), [before, _budget(e4)])


func _audit() -> void:
	# 量数记账：混合公式拆两行，D273 断言通过、总账平
	var lg := _battle(F28)
	lg.end_turn_audit = true
	var e: XEnemy = lg.enemies[0]
	XExtDot.test_hooks = {"context": func(ctx: Dictionary, _a, _b, sid: int) -> void:
		if sid == 43:
			ctx.a.properties["atk"] = 100000.0}
	_hang(e, [43, 54, 1819], lg.actors[0])
	lg.end_turn()
	XExtDot.test_hooks = {}
	var sm: Dictionary = lg.hp_audit.summary()
	var inb := 0.0
	var out := {}
	for r in sm.rows:
		if str(r.col) == "in_budget":
			inb += float(r.loss)
		elif str(r.col) == "out_budget":
			out[str(r.key)] = float(r.loss)
	_check("audit.in_budget_le_5pct", inb > 0.0 and inb <= _budget(e) + 1e-6, [inb, _budget(e)])
	_check("audit.panel_out_of_budget", out.has("state:1819") and out.has("state:43") and not out.has("state:54"), out)
	_check("audit.balanced", int(sm.recon_bad) == 0 and sm.d273.size() == 1 and bool(sm.d273[0].ok), [sm.recon_bad, sm.d273])


func _xiyou() -> void:
	# 每次重开新局：同种子开关开／关，逐条记录和血量一致，也不留账
	# 1386 亲母缠绕西游档照原式读受者当前生命（施加者幸运高 50 点＝半血），开关要是漏到西游档一眼就看得出
	XExtDot.test_hooks = {"context": func(ctx: Dictionary, _a, b, sid: int) -> void:
		if sid == 1386:
			ctx.a.properties["luk"] = float(b.luk) + 50.0}
	var got := []
	for on in [true, false]:
		XTianqiCombat.BOSS_NEG_HRG_CAP = on
		var sx := _state(false)
		var lx := _battle(4, sx)
		var ex: XEnemy = lx.enemies[0]
		_hang(ex, [35, 43, 54, 95, 164, 243, 261, 487, 1386], lx.actors[0])
		var trace := []
		for t in 3:
			lx.turn = t + 1
			ex.hp = ex.mhp
			var logs := []
			lx.turn_end_battler(ex, logs)
			trace.append([float(ex.hp), logs.map(func(l): return [str(l.get("type", "")), float(l.get("hp", 0.0)), int(l.get("state", 0))]), ex.has_meta(XTianqiCombat.META_DOT_USED)])
		got.append(trace)
	XTianqiCombat.BOSS_NEG_HRG_CAP = true
	XExtDot.test_hooks = {}
	_check("xiyou.same_seed_unchanged", str(got[0]) == str(got[1]) and not got[0].any(func(x): return x[2]) and got[0][0][1].size() >= 6, got)
