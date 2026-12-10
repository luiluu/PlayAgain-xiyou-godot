class_name XTianqiQiling
extends RefCounted
## 【cc·天启篇·未经审查】法宝浸染·器灵接口（事项 96，设计稿 天启篇_法宝浸染_v0.5 4.3；T599 J3a）。只管启封：XTianqiJinran.on（默认关）为假、
## 或西游档，开战不建本场数据，后面每个挂点第一行就返回。
## 本文件只有接口，不含任何一条词条的效果：词条（J3b 出手 4 条、J3c 护主＋法宝本身 6 条）写成监听函数放进 LISTENERS。
##
## 一、出伤 strike(logic, 持有者, 目标, 面板量, 选项)，四条出手词条都走它：
##   面板量（攻击系数型＝主攻×幅度；溢噬＝溢出量×幅度，选项 overflow）
##   → ×目标对武器元素的有效率 → 攻击系数型再过 XTianqiNoX6.scale_direct（×6 校正、天启注视 K×烙印；溢出量来源侧已乘过，不再乘）
##   → ×骑士减伤 → −首领机制免伤 → 目标自己的受击状态（React）→ 单下上限 scale_direct(主攻×hit_cap_pct%)
##   → XBattleLogic.execute_hp_damage（七首之龙段底锁、生存战锁血、混子之盾、护盾、场地规则都在里面）。
##   位置＝总账「不经伤害池的我方直接扣血」那一类（T522 v0.16），不过五池、不过档位出伤、弱者协力、助力位光环；不新开乘区。
##   必中、不暴击、不看防御和物魔承伤率（必中招打敌人现行就不看）；不经 XBattleLogic.apply，所以攻击时、命中时、击倒后的效果一条都不触发。
##   striking 为真期间，execute_hp_damage 里只跟出手者有关的那几层（专属模块的命中记账、吸血、无视护盾）跳过。
## 二、词条在不在：entries(logic, 角色)。只在出战位（logic.actors）、本命穿在身上时有；助力位、后备、沉睡格、待选空格都没有。
##   助力位核清：助力位不在 logic.actors 里，不排行动顺序、不受伤、不出手；只有换上场（tianqi_swap）才行动，那时就是出战位。
## 三、余量：left／spend（每场）、spend_turn（每自然回合）、team_spend（全队每场）。按本命实例号记，换下停用、换上接着用，不清零不转给别人。
## 四、放大池：add_bonus／amp。只放大幅度，合计封顶、取整在 XTianqiJinran.amp。
## 五、挂点（emit 发给 LISTENERS，签名 func(event: String, logic, ctx: Dictionary)；要播的记录追加进 ctx.logs）：
##   start 开战｜turn_start 回合开始（排完顺序）｜natural {a} 自然回合开始｜hit {u, skill, t, r, main 是不是主动行动那一招, over 溢出量或 -1}
##   action_end {u, skill, kills [{t, over}] 真倒下的}｜turn_end 回合末｜swap {out, in}｜down {b} 倒下｜finish 收场
##   incoming {u, t, value 可改}：我方挨打，殉印替伤之后、护盾和免死之前｜state {b, id, origin, swallow 置真＝吞掉}：过了抗性、正要挂上
##   debuff {u, b, pid, swallow}：能力值减益掷中、正要挂上

const META := "tq_qiling"
const NAME := "器灵"

static var LISTENERS: Array = []
## 正在结算器灵的一下（execute_hp_damage 里跳过出手者那几层、四骑士「这次行动打过混子」不记）
static var striking := false
## 上一场的记账（J8 量占比用）：{角色号: {own 本人经 apply 的伤害, qiling 器灵伤害, hits, kills, share 占比}}
static var last_report: Dictionary = {}
static var _cur: WeakRef = null
static var _item: Dictionary = {}


# ---- 本场数据 ----

static func on(logic) -> bool:
	return XTianqiJinran.ENABLED and logic != null and logic is Object and logic.has_meta(META)


static func _store(logic) -> Dictionary:
	return logic.get_meta(META)


static func current():
	return _cur.get_ref() if _cur != null and XTianqiJinran.ENABLED else null


static func start(logic) -> Array:
	if not XTianqiJinran.on(logic.state):
		return []
	logic.set_meta(META, {"units": {}, "bag": {}, "team": {}, "book": {}, "frames": [], "down": {}})
	_cur = weakref(logic)
	striking = false
	return emit("start", logic).logs


static func finish(logic) -> void:
	if logic == null or not logic.has_meta(META):
		return
	if on(logic):
		last_report = report(logic)
		emit("finish", logic)
	logic.remove_meta(META)
	_cur = null
	striking = false


static func emit(event: String, logic, ctx := {}) -> Dictionary:
	if not ctx.has("logs"):
		ctx.logs = []
	for l in LISTENERS:
		l.call(event, logic, ctx)
	return ctx


# ---- 词条在不在 ----

## 这个人的本命（本场第一次问时查一次）：{iid, tier, slots}；没有、没穿在身上为空
static func _unit(logic, a) -> Dictionary:
	var units: Dictionary = _store(logic).units
	var id := int(a.actor_id)
	if not units.has(id):
		var u := {}
		var it = XTianqiJinran.bound_item(logic.state, id)
		if it is Dictionary and a.raw_equip_list().any(func(e): return is_same(e, it)):
			var j := XTianqiJinran.state_of(it)
			if not j.is_empty():
				u = {"iid": str(it.get("instanceId", "")), "item": it, "bonus": [], "natural": 0, "turn": -1, "due": 0}
		if u.is_empty():
			u = {"iid": "", "item": null, "bonus": [], "natural": 0, "turn": -1, "due": 0}
		units[id] = u
	return units[id]


static func deployed(logic, a) -> bool:
	return on(logic) and a is XActor and logic.actors.has(a)


## 生效的词条 [{key, tone, tier}]，按格次序；不在出战位、没穿本命为空。倒下的人照样给（残光要），活没活着由词条自己看
static func entries(logic, a) -> Array:
	if not deployed(logic, a):
		return []
	var u := _unit(logic, a)
	if u.item == null:
		return []
	var j := XTianqiJinran.state_of(u.item)
	var tier := int(j.get("tier", 1))
	var slots: Array = j.get("slots", [])
	var out := []
	for i in mini(XTianqiJinran.slot_count(tier), slots.size()):
		if slots[i] is Dictionary and str(slots[i].get("key", "")) != "":
			out.append({"key": str(slots[i].key), "tone": str(slots[i].get("tone", "")), "tier": tier})
	return out


static func entry(logic, a, key: String) -> Dictionary:
	for e in entries(logic, a):
		if e.key == key:
			return e
	return {}


# ---- 余量、放大池 ----

static func _bag(logic, a) -> Dictionary:
	var iid := str(_unit(logic, a).iid)
	if iid == "":
		return {}
	var bags: Dictionary = _store(logic).bag
	if not bags.has(iid):
		bags[iid] = {}
	return bags[iid]


## 这件每场 cap 次的还剩几次；不在出战位 0
static func left(logic, a, key: String, cap: int) -> int:
	if not deployed(logic, a) or _unit(logic, a).item == null:
		return 0
	return maxi(0, cap - int(_bag(logic, a).get(key, 0)))


static func spend(logic, a, key: String, cap: int) -> bool:
	if left(logic, a, key, cap) <= 0:
		return false
	var b := _bag(logic, a)
	b[key] = int(b.get(key, 0)) + 1
	return true


## 每个持有者自然回合 cap 次（第几个自然回合见 natural_no）
static func spend_turn(logic, a, key: String, cap := 1) -> bool:
	if not deployed(logic, a) or _unit(logic, a).item == null:
		return false
	return spend(logic, a, "%s@%d" % [key, natural_no(logic, a)], cap)


## 全队每场合计 cap 次，换人不重置
static func team_spend(logic, key: String, cap: int) -> bool:
	if not on(logic):
		return false
	var t: Dictionary = _store(logic).team
	if int(t.get(key, 0)) >= cap:
		return false
	t[key] = int(t.get(key, 0)) + 1
	return true


## 放大池加一项（src 同名覆盖；only 非空＝只放大这一条词条）
static func add_bonus(logic, a, src: String, pct: int, only := "") -> void:
	if not on(logic):
		return
	var list: Array = _unit(logic, a).bonus
	for i in range(list.size() - 1, -1, -1):
		if list[i].src == src and list[i].only == only:
			list.remove_at(i)
	if pct > 0:
		list.append({"src": src, "pct": pct, "only": only})


## 这条词条此刻的幅度（浓＋放大池，封顶和取整在 XTianqiJinran.amp）；没有这条为 0。无定抽到的条目由 J3c 自己拼 e 传进来
static func amp(logic, a, key: String, e := {}) -> int:
	if e.is_empty():
		e = entry(logic, a, key)
	if e.is_empty() or not deployed(logic, a):
		return 0
	var pct := 0
	for b in _unit(logic, a).bonus:
		if b.only == "" or b.only == key:
			pct += int(b.pct)
	return XTianqiJinran.amp(e, int(e.tier), pct)


# ---- 出伤 ----

## 持有者物攻、魔攻较高者
static func main_attack(a) -> float:
	return maxf(float(a.atk), float(a.mat))


## 持有者武器自带的攻击元素；没武器或武器没元素为空（无属性）。多个时打谁谁最怕哪个用哪个（同伤害结算「多属性取最有利」）
static func weapon_elements(a) -> Array:
	var out := []
	for w in a.equip_list():
		if str(w.get("kind", "")) != "weapon":
			continue
		for t in w.get("traits", []):
			if int(t.code) == XBattler.TRAIT_ATTACK_ELEMENT and int(t.dataId) > 0 and not out.has(int(t.dataId)):
				out.append(int(t.dataId))
	return out


## 倒下那一刻的快照（残光用，当 strike 的 snap）
static func snapshot(a) -> Dictionary:
	return {"atk": main_attack(a), "elements": weapon_elements(a)}


## {rate, element}：目标对这些元素的有效率里最高的；吸收按 0（器灵不给敌人回血）
static func element_of(logic, t, elements: Array) -> Dictionary:
	var best := {}
	for e in elements:
		var rate := maxf(0.0, float(XTianqiElements.element_rate_for(t, int(e), false, logic, {"random": logic._rule()}, logic.state).rate))
		if best.is_empty() or rate > float(best.rate):
			best = {"rate": rate, "element": XTianqiElements.map_element_id(int(e), logic.state)}
	return best if not best.is_empty() else {"rate": 1.0, "element": 0}


## 单下最终上限（四条共用）：scale_direct(主攻×300%)，和攻击系数型同一把尺（T599 协调定 A）
static func hit_cap(a, t, atk: float) -> float:
	return floorf(XTianqiNoX6.scale_direct(a, t, floorf(atk * float(XTianqiJinran.data().get("hit_cap_pct", 300)) / 100.0)))


## 器灵的合成招：type 1、必中、无消耗无效果。只给目标的受击状态看（元素、是不是生命伤害）
static func item(element := 0) -> Dictionary:
	if _item.is_empty():
		_item = XDB.rec("Skills", 1).duplicate(true)
		_item.merge({"id": 0, "name": NAME, "description": "", "note": "", "meta": {}, "effects": [], "hitType": 0, "animationId": 0,
			"message1": "", "message2": "", "stypeId": 0, "mpCost": 0, "tpCost": 0, "tpGain": 0, "yep": {}, "lifeSteal": {}}, true)
		_item.damage.merge({"type": 1, "formula": "0", "variance": 0, "critical": false, "elementId": 0}, true)
	var out := _item.duplicate()
	out.damage = _item.damage.duplicate()
	out.damage.elementId = element
	return out


## 打 React 之前的量（纯算，不改任何东西）
static func base_value(a, t, raw: float, rate: float, overflow: bool) -> float:
	var v := floorf(maxf(0.0, raw) * rate)
	if v <= 0.0:
		return 0.0
	if not overflow:
		v = XTianqiNoX6.scale_direct(a, t, v)
	v *= XTianqiHorsemen.taken_mult(t)
	return v


## XBattleLogic.qiling_strike 在资源上下文里调：算出这一下要交给 execute_hp_damage 的量
static func settle(logic, a, t, raw: float, opts: Dictionary, el: Dictionary, skill: Dictionary) -> float:
	var v := base_value(a, t, raw, float(el.rate), bool(opts.get("overflow", false)))
	if v <= 0.0:
		return 0.0
	v = maxf(0.0, v - XTianqiLedger.boss_mech_state_flat(t, int(el.element)) * XTianqiNoX6.flat_unit(a, t))
	v = XDamage.apply_state_effects(v, skill, a, t, [], "react", true, false, logic._state_context(a, skill, t))
	var snap: Dictionary = opts.get("snap", {})
	return floorf(clampf(v, 0.0, hit_cap(a, t, float(snap.get("atk", main_attack(a))))))


## 能不能当器灵的目标：在场、活着、不是 0 血挂 IMMORTAL 等着倒的
static func can_hit(t) -> bool:
	return t is XEnemy and t.is_alive() and not t.hidden and t.hp > 0.0


## 随机一个别的活敌人（溢噬、残光）；没有返回 null
static func random_enemy(logic, except = null):
	var list: Array = logic.enemies.filter(func(e): return can_hit(e) and not is_same(e, except))
	return list[int(logic._int(0, list.size() - 1, "qiling_target"))] if not list.is_empty() else null


## 攻击系数型（随击、碎痕、残光）的面板量：主攻 × 幅度%
static func raw_attack(a, amp_pct: int, snap := {}) -> float:
	return floorf(float(snap.get("atk", main_attack(a))) * amp_pct / 100.0)


## 器灵打一下。opts：{key 词条, overflow 溢出型（来源侧已算完）, snap 倒下快照}。返回命中记录（画面照普通命中播、记进伤害详情），打不了返回 {}
static func strike(logic, a, t, raw: float, opts := {}) -> Dictionary:
	if not deployed(logic, a) or striking or not can_hit(t) or logic.is_over():
		return {}
	var els: Array = opts.get("snap", {}).get("elements", weapon_elements(a))
	var el := element_of(logic, t, els)
	striking = true
	var r: Dictionary = logic.qiling_strike(a, t, item(int(el.element)), raw, opts, el)
	striking = false
	r.qiling = {"name": NAME, "key": str(opts.get("key", "")), "element": int(el.element), "rate": float(el.rate)}
	var b := _book(logic, a)
	b.qiling += float(r.record_hp)
	b.hits += 1
	if bool(r.died):
		b.kills += 1
	return r


# ---- 记账 ----

static func _book(logic, a) -> Dictionary:
	var d: Dictionary = _store(logic).book
	var id := int(a.actor_id)
	if not d.has(id):
		d[id] = {"own": 0.0, "qiling": 0.0, "hits": 0, "kills": 0}
	return d[id]


## {角色号: {own, qiling, hits, kills, share}}；share＝器灵占最终总伤（含器灵）的比例
static func report(logic) -> Dictionary:
	if not on(logic):
		return {}
	var out := {}
	for id in _store(logic).book:
		var b: Dictionary = _store(logic).book[id].duplicate()
		var sum: float = b.own + b.qiling
		b.share = b.qiling / sum if sum > 0.0 else 0.0
		out[id] = b
	return out


# ---- 挂点（XBattleLogic、XBattler 调） ----

## 回合开始、顺序排好之后：记每人这一回合排了几次
static func start_turn(logic) -> Array:
	if not on(logic):
		return []
	for a in logic.actors:
		if a is XActor:
			_unit(logic, a).due = logic.current_order.count(a)
	return emit("turn_start", logic).logs


## act 开头。自然回合＝这人本回合第一次按顺序轮到的行动：还没轮过，且不是插在前面的再动（顺序里剩的已经少于开头排的）。被控跳过的也算轮到
static func act_begin(logic, u, skill) -> Array:
	if not on(logic):
		return []
	_store(logic).frames.append({"u": u, "skill": skill, "main": true, "over": {}})
	if not deployed(logic, u):
		return []
	var un := _unit(logic, u)
	var rest: int = logic.current_order.count(u)
	if int(un.turn) == int(logic.turn) or (rest > 0 and rest >= int(un.due)):
		return []
	un.turn = int(logic.turn)
	un.natural = int(un.natural) + 1
	return emit("natural", logic, {"a": u}).logs


## 这人打到第几个自然回合（本场）
static func natural_no(logic, a) -> int:
	return int(_unit(logic, a).natural)


## 主动行动那一招执行完：之后的派生、追加不算主动
static func main_end(logic) -> void:
	if on(logic) and not _store(logic).frames.is_empty():
		_store(logic).frames[-1].main = false


## apply 收尾：记本人伤害、溢出，发 hit。溢出＝这一下最终扣的量（过完护盾、段底锁等）−打之前的血；嫁祸转走的不算
static func after_apply(logic, u, skill: Dictionary, t, hp_before: float, r: Dictionary) -> void:
	if not on(logic) or not (u is XActor) or not (t is XEnemy) or bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return
	_book(logic, u).own += floorf(maxf(0.0, float(r.get("record_hp", 0.0))))
	var frames: Array = _store(logic).frames
	var f: Dictionary = frames[-1] if not frames.is_empty() and is_same(frames[-1].u, u) else {}
	var over := -1.0
	if hp_before > 0.0 and t.hp <= 0.0 and not r.has("hit_target"):
		over = maxf(0.0, float(r.get("hp", 0.0)) - hp_before)
		if not f.is_empty():
			f.over[t] = [over, int(t.immortal_rescues)]
	var main: bool = not f.is_empty() and bool(f.main) and f.skill is Dictionary and int(f.skill.get("id", -1)) == int(skill.get("id", 0))
	emit("hit", logic, {"u": u, "skill": skill, "t": t, "r": r, "main": main, "over": over})


## act 收尾（七首之龙看断首之前）：真倒下的（没被救回、没复活）连同溢出交给 action_end
static func act_end(logic, u, skill) -> Array:
	if not on(logic) or _store(logic).frames.is_empty():
		return []
	var f: Dictionary = _store(logic).frames.pop_back()
	var kills := []
	for t in f.over:
		if t.is_dead():
			kills.append({"t": t, "over": float(f.over[t][0]) if int(f.over[t][1]) == int(t.immortal_rescues) else 0.0})
	return emit("action_end", logic, {"u": u, "skill": skill, "kills": kills}).logs


static func end_turn(logic) -> Array:
	if not on(logic) or logic.is_over():
		return []
	return emit("turn_end", logic).logs


## 换人之后：出战位已经换好，余量按本命实例号记着，不用搬
static func on_swap(logic, out_a, in_a) -> void:
	if not on(logic):
		return
	var o := _unit(logic, out_a)
	_unit(logic, in_a).due = int(o.due)
	emit("swap", logic, {"out": out_a, "in": in_a})


## XBattleLogic._die 末尾；同一次倒下只发一次（复活后再倒下再发）
static func on_die(logic, b) -> void:
	if not on(logic):
		return
	var down: Dictionary = _store(logic).down
	for x in down.keys():
		if not x.is_dead():
			down.erase(x)
	if b.is_dead() and not down.has(b):
		down[b] = true
		emit("down", logic, {"b": b, "by_qiling": striking})


## execute_hp_damage 里、殉印替伤之后：我方挨打（挡灾）
static func incoming(logic, u, t, value: float) -> float:
	if not on(logic) or value <= 0.0 or not (t is XActor) or not t.is_alive():
		return value
	return maxf(0.0, float(emit("incoming", logic, {"u": u, "t": t, "value": value}).value))


## XBattler.add_state 最后一道门：过了抗性、真要挂上时问（吞咽）。真＝吞掉、不挂
static func swallows_state(b, id: int) -> bool:
	var logic = current()
	if logic == null or id == 1 or not deployed(logic, b) or not b.is_alive() or b.traits_set(XBattler.TRAIT_STATE_RESIST).has(id):
		return false
	return bool(emit("state", logic, {"b": b, "id": id, "origin": b.lifecycle_context.get("attacker"), "swallow": false}).swallow)


## 能力值减益掷中之后（XBattleLogic.add_debuff_effect）
static func swallows_debuff(logic, u, b, pid: int) -> bool:
	if not deployed(logic, b) or not b.is_alive():
		return false
	return bool(emit("debuff", logic, {"u": u, "b": b, "pid": pid, "swallow": false}).swallow)
