class_name XTianqiQilingWords
extends RefCounted
## 【cc·天启篇·未经审查】法宝浸染·器灵词条，出手 4 条（事项 96，设计稿 天启篇_法宝浸染_v0.5 5.2 第 1～4 条；T600 J3b）。只管启封：
## 挂在 XTianqiQiling.LISTENERS 上，浸染开关关着或西游档时接口不发事件，这里一句不跑。
## 幅度、次数全在 tianqi_data/jinran.json 的 affixes；出伤一律走 XTianqiQiling.strike（单下上限、首领规则、不暴击不连锁都在那边）。
## 四条都只在出战位、穿着本命时生效（XTianqiQiling.entries）；换下停，换上接着用。
##
## 随击 suiji：自然回合那一次行动（XTianqiQiling.act_begin 认的；再动、插队的不算）收尾时，主动那一招直接命中过的敌人里，
##   按命中先后第一个还活着的挨一下；全死了就没有，不补到下一次行动。反击、派生、扩散溅射、再释放、器灵自己打的都不算命中（T773 的直接命中标记）。
## 碎痕 suihen：每次主动行动，主动那一招直接命中的每个敌人各留 1 道痕（多段也 1 道），满 need 道封顶；行动收尾时，这次命中的敌人里
##   第一个满痕的震碎（痕清零），每自然回合 per_turn 次，用完了满痕留着等下次打中。
##   清零：痕按「持有者×敌人」记，换目标不清（各敌人各记各的）；敌人倒下、复活、0 血被救回（都算另一条命，XBattler.life_no）清；战斗结束随本场数据清。
##   持有者换下、倒下不清，回来接着攒。
## 溢噬 yishi：持有者打倒敌人的那一下（主动、派生、反击都算；焚雷、影猎附伤补的刀也算同一下），行动收尾时确认真倒下了，
##   溢出×幅度打另一个随机活敌人。一次行动打倒好几个只认最后一个有溢出的（战真印余段转移、大刀阔斧都先结算完）；溢出 0 不触发也不占次数。
##   持续伤害、七印处决／落星、器灵打倒的没有溢出，不算。
## 残光 canguang：持有者倒下时留下，用倒下前最后一刻的攻击和元素；此后每个回合末打一个随机敌人，turns 次打完为止。
##   复活就散（之后再倒也没有，每场 1 次）；倒着被换下时停、换回来接着数。全灭照常判（器灵不在 logic.actors 里）。

const KEY := "words"


static func on_event(event: String, logic, ctx: Dictionary) -> void:
	match event:
		"hit":
			_hit(logic, ctx)
		"action_end":
			_action_end(logic, ctx)
			_snaps(logic)
		"down":
			_down(logic, ctx.b)
		"incoming":
			_snap(logic, ctx.t)
		"turn_end":
			_ghosts(logic, ctx)
			_snaps(logic)
		"start", "turn_start", "natural", "swap":
			_snaps(logic)


static func _st(logic) -> Dictionary:
	return XTianqiQiling._store(logic).get_or_add(KEY, {"marks": {}, "kills": [], "ghosts": {}, "snaps": {}})


static func _num(key: String, field: String, dflt: int) -> int:
	return int(XTianqiJinran.affix(key).get(field, dflt))


# ---- 命中：记账，不出手 ----

static func _hit(logic, ctx: Dictionary) -> void:
	if bool(ctx.main):
		var list: Array = ctx.frame.get_or_add("direct", [])
		if not list.has(ctx.t):
			list.append(ctx.t)
	if float(ctx.over) >= 0.0:
		var kills: Array = _st(logic).kills
		for i in range(kills.size() - 1, -1, -1):
			if is_same(kills[i].t, ctx.t):
				kills.remove_at(i)
		kills.append({"a": ctx.u, "t": ctx.t, "over": float(ctx.over), "life": int(ctx.t.life_no)})


# ---- 行动收尾 ----

static func _action_end(logic, ctx: Dictionary) -> void:
	var a = ctx.u
	var hit: Array = ctx.frame.get("direct", [])
	if a is XActor and not hit.is_empty() and a.is_alive():
		if bool(ctx.frame.get("natural", false)):
			_suiji(logic, a, hit, ctx.logs)
		_suihen(logic, a, hit, ctx.logs)
	_yishi(logic, ctx.logs)


static func _strike(logic, a, t, raw: float, opts: Dictionary, logs: Array) -> bool:
	var r := XTianqiQiling.strike(logic, a, t, raw, opts)
	if r.is_empty():
		return false
	logs.append(r)
	return true


static func _suiji(logic, a, hit: Array, logs: Array) -> void:
	var pct := XTianqiQiling.amp(logic, a, "suiji")
	if pct <= 0:
		return
	for t in hit:
		if XTianqiQiling.can_hit(t):
			_strike(logic, a, t, XTianqiQiling.raw_attack(a, pct), {"key": "suiji"}, logs)
			return


static func _suihen(logic, a, hit: Array, logs: Array) -> void:
	var pct := XTianqiQiling.amp(logic, a, "suihen")
	if pct <= 0:
		return
	var need := _num("suihen", "need", 5)
	var marks: Dictionary = _st(logic).marks.get_or_add(a, {})
	var full := []
	for t in hit:
		if not XTianqiQiling.can_hit(t):
			continue
		var m := mini(need, marks_on(logic, a, t) + 1)
		marks[t] = {"n": m, "life": int(t.life_no)}
		if m >= need:
			full.append(t)
	if full.is_empty() or logic.is_over() or not XTianqiQiling.spend_turn(logic, a, "suihen", _num("suihen", "per_turn", 1)):
		return
	if _strike(logic, a, full[0], XTianqiQiling.raw_attack(a, pct), {"key": "suihen"}, logs):
		marks.erase(full[0])


## a 在 t 身上留了几道痕
static func marks_on(logic, a, t) -> int:
	if not XTianqiQiling.on(logic):
		return 0
	var m: Dictionary = _st(logic).marks.get(a, {}).get(t, {})
	return int(m.n) if not m.is_empty() and int(m.life) == int(t.life_no) else 0


## 认已经真倒下的；还挂着暂缓阵亡的留到下一次收尾，救回来的（换了一条命）作废
static func _yishi(logic, logs: Array) -> void:
	var st := _st(logic)
	var last := {}
	var rest := []
	for k in st.kills:
		if int(k.life) != int(k.t.life_no):
			continue
		if not k.t.is_dead():
			rest.append(k)
		elif k.over > 0.0:
			last[k.a] = k
	st.kills = rest
	for a in last:
		var pct := XTianqiQiling.amp(logic, a, "yishi")
		if pct <= 0 or a.is_dead() or logic.is_over():
			continue
		var raw := floorf(float(last[a].over) * pct / 100.0 / XTianqiNoX6.dr(last[a].t))  # T996：溢出量是按倒下那只怪的血算的，折血多出来的那份退掉（打到下一只还要过它的 React）
		if raw <= 0.0 or not logic.enemies.any(func(e): return XTianqiQiling.can_hit(e)):
			continue
		if XTianqiQiling.spend_turn(logic, a, "yishi", _num("yishi", "per_turn", 1)):
			_strike(logic, a, XTianqiQiling.random_enemy(logic, last[a].t), raw, {"key": "yishi", "overflow": true}, logs)


# ---- 倒下、残光 ----

static func _down(logic, b) -> void:
	var st := _st(logic)
	if b is XEnemy:
		for a in st.marks:
			st.marks[a].erase(b)
		return
	var e := XTianqiQiling.entry(logic, b, "canguang")
	if e.is_empty() or not XTianqiQiling.spend(logic, b, "canguang", _num("canguang", "per_battle", 1)):
		return
	var turns: Array = XTianqiJinran.affix("canguang").get("turns", [1])
	st.ghosts[b] = {"left": int(turns[clampi(int(e.tier), 1, turns.size()) - 1]), "pct": XTianqiQiling.amp(logic, b, "canguang", e),
		"snap": st.snaps.get(b, XTianqiQiling.snapshot(b)), "life": int(b.life_no)}


## 带残光的活人此刻的攻击和元素：倒下的事件发出来时状态、增减益已经清掉了，要用倒下前最后一次的
static func _snap(logic, a) -> void:
	if a is XActor and a.is_alive() and not XTianqiQiling.entry(logic, a, "canguang").is_empty():
		_st(logic).snaps[a] = XTianqiQiling.snapshot(a)


static func _snaps(logic) -> void:
	for a in logic.actors:
		_snap(logic, a)


static func _ghosts(logic, ctx: Dictionary) -> void:
	var ghosts: Dictionary = _st(logic).ghosts
	for a in ghosts.keys():
		var g: Dictionary = ghosts[a]
		if a.is_alive() or int(a.life_no) != int(g.life):
			ghosts.erase(a)
			continue
		if not XTianqiQiling.deployed(logic, a):
			continue
		if logic.is_over():
			return
		var t = XTianqiQiling.random_enemy(logic)
		if t != null:
			_strike(logic, a, t, XTianqiQiling.raw_attack(a, int(g.pct), g.snap), {"key": "canguang", "snap": g.snap}, ctx.logs)
		g.left = int(g.left) - 1
		if int(g.left) <= 0:
			ghosts.erase(a)
