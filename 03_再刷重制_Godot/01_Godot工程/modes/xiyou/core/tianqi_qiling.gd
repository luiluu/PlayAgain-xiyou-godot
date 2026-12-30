class_name XTianqiQiling
extends RefCounted
## 【cc·天启篇·未经审查】法宝浸染·器灵接口（事项 96，设计稿 天启篇_法宝浸染_v0.5 4.3；T599 J3a）。只管启封：XTianqiJinran.on（默认关）为假、
## 或西游档，开战不建本场数据，后面每个挂点第一行就返回。
## 本文件只有接口，不含任何一条词条的效果：词条写成监听函数放进 LISTENERS（出手 4 条在 XTianqiQilingWords，T600；护主＋法宝本身 6 条在 XTianqiQilingGuard，T601；先 Guard 后 Words：无定先抽好）。
##
## 一、出伤 strike(logic, 持有者, 目标, 面板量, 选项)，四条出手词条都走它：
##   面板量（攻击系数型＝主攻×幅度；溢噬＝溢出量×幅度，选项 overflow）
##   → ×目标对武器元素的有效率 → 攻击系数型再过 XTianqiNoX6.scale_direct（×6 校正、天启注视 K×烙印；溢出量来源侧已乘过，不再乘）
##   → ×骑士减伤 → −首领机制免伤 → 目标自己的受击状态（React）→ 单下上限 scale_direct(主攻×hit_cap_pct%)
##   → XBattleLogic.execute_hp_damage（场地放大之后再夹一次上限 cap()，最终扣血不超过它；七首之龙段底锁、生存战锁血、混子之盾、护盾、场地规则都在里面）。
##   位置＝总账「不经伤害池的我方直接扣血」那一类（T522 v0.16），不过五池、不过档位出伤、弱者协力、助力位光环；不新开乘区。
##   必中、不暴击、不看防御和物魔承伤率（必中招打敌人现行就不看）；不经 XBattleLogic.apply，所以攻击时、命中时、击倒后的效果一条都不触发。
##   striking 为真期间，execute_hp_damage 里只跟出手者有关的那几层（专属模块的命中记账、吸血、无视护盾）跳过。
## 二、词条在不在：entries(logic, 角色)。只在出战位（logic.actors）、本命穿在身上时有；助力位、后备、沉睡格、待选空格都没有。
##   助力位核清：助力位不在 logic.actors 里，不排行动顺序、不受伤、不出手；只有换上场（tianqi_swap）才行动，那时就是出战位。
## 三、余量：left／spend（每场）、spend_turn（每自然回合）、team_spend（全队每场）。按本命实例号记，换下停用、换上接着用，不清零不转给别人。
## 四、放大池：add_bonus／amp。只放大幅度，合计封顶、取整在 XTianqiJinran.amp。
## 五、挂点（emit 发给 LISTENERS，签名 func(event: String, logic, ctx: Dictionary)；要播的记录追加进 ctx.logs）：
##   记录怎么到画面：开战、回合、自然回合、行动收尾的直接并进返回的战报；命中、受击、状态、减益、倒下的插到触发它的那条命中后面
##   （找不到那条就排在这次行动末尾）；换人的等换完图再播（XBattleLogic.act 返回的战报里带 after_swap）；finish 的不播。
##   strike 出的命中记录由监听自己追加进 ctx.logs，不追加就不弹字、不进伤害统计。
##   start 开战｜turn_start 回合开始（排完顺序）｜natural {a} 自然回合开始（轮到他、选招之前；直接调 act 的在行动开头）｜hit {u, skill, t, r, main 是不是主动行动那一招的直接命中, over 溢出量或 -1, frame 行动帧，不是 u 的行动为 {}}
##   action_end {u, skill, kills [{t, over}] 真倒下的, frame 行动帧（natural＝自然回合那一次）}｜turn_end 回合末｜swap {out, in}｜down {b, by_qiling 器灵打的, by {a, key}} 倒下（暂缓阵亡的等真倒下才发；每条命一次）｜finish 收场
##   incoming {u, t, value 可改}：我方挨打，殉印替伤之后、护盾和免死之前｜state {b, id, origin, source 挂它的人（技能效果、行动序列、元素效果才有，见 source）, swallow 置真＝吞掉}：过了抗性、正要挂上
##   debuff {u, b, pid, swallow}：能力值减益（技能效果、行动序列）过了别的拦截、正要挂上，u 没有来路时为 null

const META := "tq_qiling"
const NAME := "器灵"

static var LISTENERS: Array = [XTianqiQilingGuard.on_event, XTianqiQilingWords.on_event]
## 正在结算器灵的一下（execute_hp_damage 里跳过出手者那几层、四骑士「这次行动打过混子」不记）
static var striking := false
## 上一场的记账（J8 量占比用）：{角色号: {own 本人经 apply 的伤害, qiling 器灵伤害, hits, kills, share 占比}}
static var last_report: Dictionary = {}
## 器灵打倒的那一次 down 正在发：监听里出不了手（不连锁；暂缓阵亡的倒下不在 striking 里，靠它）
static var _chaining := false
## 正在打的这一下：{a, key, t}、它的单下上限
static var _strike: Dictionary = {}
static var _cap := 0.0
static var _cur: WeakRef = null
static var _item: Dictionary = {}
## 正在往人身上挂状态、减益的是谁：技能效果、行动序列、元素效果这三条路设，别的路（机制直接挂、事件）为 null。吞咽靠它认来路
static var source = null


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
	logic.set_meta(META, {"units": {}, "bag": {}, "team": {}, "book": {}, "frames": [],
		"down": {}, "down_by": {}, "zero": {}, "pending": [], "invoke": 0, "swap_logs": []})
	for b in logic.actors + logic.enemies:
		if b.is_dead():
			_store(logic).down[b] = int(b.life_no)  # 开战前就倒着的不算本场倒下
	_cur = weakref(logic)
	source = null
	striking = false
	_chaining = false
	return emit("start", logic).logs


static func finish(logic) -> void:
	if logic == null or not logic.has_meta(META):
		return
	if on(logic):
		last_report = report(logic)
		emit("finish", logic)
	logic.remove_meta(META)
	_cur = null
	source = null
	striking = false
	_chaining = false


static func emit(event: String, logic, ctx := {}) -> Dictionary:
	if not ctx.has("logs"):
		ctx.logs = []
	for l in LISTENERS:
		l.call(event, logic, ctx)
	if not ctx.logs.is_empty():
		ctx.logs = _flat(ctx.logs)
	return ctx


# ---- 战报：监听要播的记录送到画面 ----

## 打上 qiling_log，器灵一下里引出的记录（倒下等，strike 记在 qiling_tail）摊到它后面
static func _flat(logs: Array) -> Array:
	var out := []
	for e in logs:
		if not e is Dictionary:
			continue
		e.qiling_log = true
		out.append(e)
		if e.has("qiling_tail"):
			out.append_array(e.qiling_tail)
			e.erase("qiling_tail")
	return out


## 排进待插：anchor＝触发它的那条命中记录，null＝还不知道（等这次 apply 收尾认领，或就近并进战报）
static func _deliver(logic, logs: Array, anchor = null) -> void:
	if not logs.is_empty():
		_store(logic).pending.append([anchor, logs])


static func invoke_begin(logic) -> void:
	_store(logic).invoke += 1


## XBattleLogic._invoke 收尾：插到各自的命中后面；最外层那一次把没主的排在末尾
static func invoke_end(logic, list: Array) -> Array:
	if not on(logic):
		return list
	_store(logic).invoke -= 1
	_splice(logic, list, 0)
	if int(_store(logic).invoke) <= 0:
		list.append_array(take_loose(logic))
	return list


## 命中在 list 第 from 条之后（含）的就地插入；找不到的留着
static func _splice(logic, list: Array, from: int) -> void:
	var rest := []
	for p in _store(logic).pending:
		var at := -1
		if p[0] != null:
			for i in range(maxi(0, from), list.size()):
				if is_same(list[i], p[0]):
					at = i
					break
		if at < 0:
			rest.append(p)
			continue
		var id: int = list[at].get_or_add("qiling_after", 0)
		var pos := at + 1 + id
		list[at].qiling_after = id + p[1].size()
		for k in p[1].size():
			list.insert(pos + k, p[1][k])
		var nx := pos + int(p[1].size())
		if nx < list.size() and list[nx] is Dictionary and str(list[nx].get("type", "")) == "counter":
			list[nx].after_hit = false  # 画面：「挨打→反击」中间隔了器灵，两边各自开合日志行（sequence_player._play_results）
	_store(logic).pending = rest


static func take_loose(logic) -> Array:
	if not on(logic):
		return []
	var out := []
	var rest := []
	for p in _store(logic).pending:
		if p[0] == null:
			out.append_array(p[1])
		else:
			rest.append(p)
	_store(logic).pending = rest
	return out


static func take_all(logic) -> Array:
	var out := []
	for p in _store(logic).pending:
		out.append_array(p[1])
	_store(logic).pending = []
	return out


## act 末尾：补发没走 _die 的倒下；还没插进去的，命中在这份战报里（专属模块直接 apply 的）就插，不在就排末尾。
## 画面已经拿走的前缀（XBattleStream）不能再插
static func act_close(logic, logs: Array) -> void:
	if not on(logic):
		return
	_sweep(logic)
	var stream = logic._stream
	_splice(logic, logs, maxi(0, stream.out.size() - 1) if stream != null else 0)
	logs.append_array(take_all(logic))


static func take_swap(logic) -> Array:
	if not on(logic):
		return []
	var out: Array = _store(logic).swap_logs
	_store(logic).swap_logs = []
	return out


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
				u = {"iid": str(it.get("instanceId", "")), "item": it, "bonus": [], "natural": 0, "turn": -1, "due": 0, "wuding": "", "ready": -1, "logs": []}
		if u.is_empty():
			u = {"iid": "", "item": null, "bonus": [], "natural": 0, "turn": -1, "due": 0, "wuding": "", "ready": -1, "logs": []}
		units[id] = u
	return units[id]


static func deployed(logic, a) -> bool:
	return on(logic) and a is XActor and logic.actors.has(a)


## 生效的词条 [{key, tone, tier}]，按格次序；不在出战位、没穿本命为空。倒下的人照样给（残光要），活没活着由词条自己看
static func entries(logic, a) -> Array:
	return own_entries(logic, a) if deployed(logic, a) else []


## 同上，不问在不在出战位（开战快照要给助力位也算）。无定抽到的那条排在最后，浓淡按淡
static func own_entries(logic, a) -> Array:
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
	if u.wuding != "" and out.any(func(x): return x.key == "wuding"):
		out.append({"key": u.wuding, "tone": "dan", "tier": tier})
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
	return {"atk": main_attack(a), "elements": weapon_elements(a), "type": XTianqiResist.mech_type("qiling:attack", a)}


## {rate, element}：目标对这些元素的有效率里最高的；吸收按 0（器灵不给敌人回血）
static func element_of(logic, t, elements: Array) -> Dictionary:
	var best := {}
	for e in elements:
		var rate := maxf(0.0, float(XTianqiElements.element_rate_for(t, int(e), false, logic, {"random": logic._rule()}, logic.state).rate))
		if best.is_empty() or rate > float(best.rate):
			best = {"rate": rate, "element": XTianqiElements.map_element_id(int(e), logic.state)}
	return best if not best.is_empty() else {"rate": 1.0, "element": 0}


## 单下最终上限：词条可覆盖默认档，和攻击系数型走同一套直接伤害缩放。
static func hit_cap(a, t, atk: float, key := "") -> float:
	return floorf(XTianqiNoX6.scale_direct(a, t, floorf(atk * XTianqiJinran.hit_cap_pct(key) / 100.0)))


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
## logic 不给时用正在打的那场；type＝倒下快照里记的物理／魔法（残光出手时持有者的状态已经清了）
static func base_value(a, t, raw: float, rate: float, overflow: bool, logic = null, type := "") -> float:
	var v := floorf(maxf(0.0, raw) * rate)
	if v <= 0.0:
		return 0.0
	if not overflow:
		v = XTianqiNoX6.scale_direct(a, t, v, true, true)  # 后面还要过目标 React
		v *= XTianqiResist.mech_rate(logic if logic != null else XAlienBattle.active_logic(), a, t, "qiling:attack", type)  # T889（D511）：按攻击算的过抗性；溢出型来源侧已经过了
	v *= XTianqiHorsemen.taken_mult(t)
	return v


## XBattleLogic.qiling_strike 在资源上下文里调：算出这一下要交给 execute_hp_damage 的量
static func settle(logic, a, t, raw: float, opts: Dictionary, el: Dictionary, skill: Dictionary) -> float:
	var snap: Dictionary = opts.get("snap", {})
	var v := base_value(a, t, raw, float(el.rate), bool(opts.get("overflow", false)), logic, str(snap.get("type", "")))
	if v <= 0.0:
		return 0.0
	v = maxf(0.0, v - XTianqiLedger.boss_mech_state_flat(t, int(el.element)) * XTianqiNoX6.flat_unit(a, t))
	v = XDamage.apply_state_effects(v, skill, a, t, [], "react", true, false, logic._state_context(a, skill, t))
	_cap = hit_cap(a, t, float(snap.get("atk", main_attack(a))), str(opts.get("key", "")))
	return floorf(clampf(v, 0.0, _cap))


## XBattleLogic 扣血链里（场地放大之后、真扣血之前各一次）：器灵这一下对它的目标最多扣 hit_cap；别的伤害原样
static func cap(t, value: float) -> float:
	if not striking or not is_same(_strike.get("t"), t):
		return value
	return minf(value, _cap)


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
	if not deployed(logic, a) or striking or _chaining or not can_hit(t) or logic.is_over():
		return {}
	var els: Array = opts.get("snap", {}).get("elements", weapon_elements(a))
	var el := element_of(logic, t, els)
	var st := _store(logic)
	var mark: int = st.pending.size()
	striking = true
	_strike = {"a": a, "key": str(opts.get("key", "")), "t": t}
	_cap = 0.0
	var r: Dictionary = logic.qiling_strike(a, t, item(int(el.element)), raw, opts, el)
	striking = false
	if t.hp <= 0.0 and not t.is_dead():
		st.zero[t] = {"a": a, "key": _strike.key, "life": int(t.life_no)}  # 暂缓阵亡：真倒下时再归因（on_die）
	_strike = {}
	# 这一下里引出的记录（倒下、反弹打到持有者等）跟在它后面播
	var tail := []
	while st.pending.size() > mark:
		tail = st.pending.pop_back()[1] + tail
	if not tail.is_empty():
		r.qiling_tail = tail
	r.qiling_views = r.views
	r.qiling = {"name": NAME, "key": str(opts.get("key", "")), "element": int(el.element), "rate": float(el.rate)}
	var b := _book(logic, a)
	b.qiling += float(r.record_hp)
	b.hits += 1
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
	_sweep(logic)
	var out := take_all(logic)
	out.append_array(emit("turn_start", logic).logs)
	out.append_array(take_all(logic))
	return out


## act 开头。自然回合＝这人本回合第一次按顺序轮到的行动：还没轮过，且不是插在前面的再动（顺序里剩的已经少于开头排的）。被控跳过的也算轮到
static func act_begin(logic, u, skill) -> Array:
	if not on(logic):
		return []
	var f := {"u": u, "skill": skill, "main": true, "over": {}}
	_store(logic).frames.append(f)
	if not deployed(logic, u):
		return []
	turn_ready(logic, u)
	var un := _unit(logic, u)
	if int(un.ready) == int(logic.turn):
		f.natural = true
	un.ready = -1
	var logs: Array = un.logs
	un.logs = []
	return logs


## 轮到这个人（XBattleLogic.next_subject 取出来，还没选招）：是自然回合就发 natural，要播的记录攒到行动开头。一回合只认一次
static func turn_ready(logic, u) -> void:
	if not deployed(logic, u):
		return
	var un := _unit(logic, u)
	var rest: int = logic.current_order.count(u)
	if int(un.turn) == int(logic.turn) or (rest > 0 and rest >= int(un.due)):
		return
	un.turn = int(logic.turn)
	un.ready = int(logic.turn)
	un.natural = int(un.natural) + 1
	un.logs = emit("natural", logic, {"a": u}).logs


## 这人打到第几个自然回合（本场）
static func natural_no(logic, a) -> int:
	return int(_unit(logic, a).natural)


## 主动行动那一招执行完：之后的派生、追加不算主动
static func main_end(logic) -> void:
	if on(logic) and not _store(logic).frames.is_empty():
		_store(logic).frames[-1].main = false


## apply 收尾：记本人伤害、溢出，发 hit。direct＝T773 的直接命中标记（null＝那边开关关着，不管）。溢出＝这一下最终扣的量（过完护盾、段底锁等）−打之前的血；嫁祸转走的不算
static func after_apply(logic, u, skill: Dictionary, t, hp_before: float, r: Dictionary, direct = null) -> void:
	if not on(logic) or XTianqiLedger.is_recast(logic):
		return
	for p in _store(logic).pending:
		if p[0] == null:
			p[0] = r  # 这一击里引出的（挡灾、吞咽、倒下）：跟在这条命中后面
	if not (u is XActor) or not (t is XEnemy) or bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return
	_book(logic, u).own += floorf(maxf(0.0, float(r.get("record_hp", 0.0))))
	var frames: Array = _store(logic).frames
	var f: Dictionary = frames[-1] if not frames.is_empty() and is_same(frames[-1].u, u) else {}
	var over := -1.0
	if hp_before > 0.0 and t.hp <= 0.0 and not r.has("hit_target"):
		over = maxf(0.0, float(r.get("hp", 0.0)) + float(r.get("orb_lethal_net", 0.0)) - hp_before)  # 焚雷／影猎附伤补的刀跟这一下合着算（T600）
		if not f.is_empty():
			f.over[t] = [over, int(t.life_no)]
	var main: bool = not f.is_empty() and bool(f.main) and f.skill is Dictionary and int(f.skill.get("id", -1)) == int(skill.get("id", 0)) and direct != false and not XTianqiAttackLine.is_tail(logic)
	if XTianqiAttackLine.is_tail(logic) and t.hp > 0.0:
		return  # T977：尾击没打倒人就不算命中一次
	if LISTENERS.is_empty():
		return
	var before: Dictionary = logic.views([t, u])
	var logs: Array = emit("hit", logic, {"u": u, "skill": skill, "t": t, "r": r, "main": main, "over": over, "frame": f}).logs
	if not logs.is_empty():
		r.qiling_views = before
		_deliver(logic, logs, r)


## act 收尾（七首之龙看断首之前）：真倒下的（没被救回、没复活）连同溢出交给 action_end
static func act_end(logic, u, skill) -> Array:
	if not on(logic) or _store(logic).frames.is_empty():
		return []
	_sweep(logic)
	var f: Dictionary = _store(logic).frames.pop_back()
	var kills := []
	for t in f.over:
		var same: bool = int(f.over[t][1]) == int(t.life_no)
		if t.is_dead() and (same or not bool(_store(logic).down_by.get(t, false))):  # 救回之后又被器灵打倒的不算这次行动打倒
			kills.append({"t": t, "over": float(f.over[t][0]) if same else 0.0})
	return emit("action_end", logic, {"u": u, "skill": skill, "kills": kills, "frame": f}).logs


static func end_turn(logic) -> Array:
	if not on(logic):
		return []
	_sweep(logic)
	var out := take_all(logic)
	if not logic.is_over():
		out.append_array(emit("turn_end", logic).logs)
	_sweep(logic)
	out.append_array(take_all(logic))
	return out


## 换人之后：出战位已经换好，余量按本命实例号记着，不用搬
static func on_swap(logic, out_a, in_a) -> void:
	if not on(logic):
		return
	var o := _unit(logic, out_a)
	_unit(logic, in_a).due = int(o.due)
	var logs: Array = emit("swap", logic, {"out": out_a, "in": in_a}).logs
	for l in logs:
		l.after_swap = true
	_store(logic).swap_logs.append_array(logs)


## XBattleLogic._die 末尾：真倒下才发，每条命（XBattler.life_no）只发一次。归因：正在打它的这一下，或把它打到 0 血暂缓阵亡的那一下
## （之后被救回过，life_no 变了，那一下作废）
static func on_die(logic, b) -> void:
	if not on(logic) or not b.is_dead():
		return
	var st := _store(logic)
	var life := int(b.life_no)
	if int(st.down.get(b, -1)) == life:
		return
	st.down[b] = life
	if XTianqiLedger.is_recast(logic):
		st.zero.erase(b)
		st.down_by[b] = false
		return  # T826 R1：再释放击倒保留倒地，但不触发器灵 down 追加效果（同时记 down 防 _sweep 补发）
	var by := {}
	if striking and is_same(_strike.get("t"), b):
		by = _strike
	elif st.zero.has(b) and int(st.zero[b].life) == life:
		by = st.zero[b]
	st.zero.erase(b)
	st.down_by[b] = not by.is_empty()
	var ctx := {"b": b, "by_qiling": not by.is_empty(), "by": {}}
	var prev := _chaining
	if not by.is_empty():
		ctx.by = {"a": by.a, "key": by.key}
		_book(logic, by.a).kills += 1
		_chaining = true
	var logs: Array = emit("down", logic, ctx).logs
	_chaining = prev
	_deliver(logic, logs)


## 没走 _die 的倒下（持续伤害、模块直接扣血等）在行动、回合的交界补发
static func _sweep(logic) -> void:
	for b in logic.actors + logic.enemies:
		if b.is_dead():
			on_die(logic, b)


## execute_hp_damage 里、殉印替伤之后：我方挨打（挡灾）
static func incoming(logic, u, t, value: float) -> float:
	if not on(logic) or value <= 0.0 or not (t is XActor) or not t.is_alive():
		return value
	var ctx := emit("incoming", logic, {"u": u, "t": t, "value": value})
	_deliver(logic, ctx.logs)
	return maxf(0.0, float(ctx.value))


## XBattler.add_state 最后一道门：过了抗性、真要挂上时问（吞咽）。真＝吞掉、不挂
static func swallows_state(b, id: int) -> bool:
	var logic = current()
	if logic == null or id == 1 or bool(b.lifecycle_context.get("preview", false)) or not deployed(logic, b) or not b.is_alive() or b.traits_set(XBattler.TRAIT_STATE_RESIST).has(id):
		return false
	var ctx := emit("state", logic, {"b": b, "id": id, "origin": b.lifecycle_context.get("attacker"), "source": source, "swallow": false})
	_deliver(logic, ctx.logs)
	return bool(ctx.swallow)


## 能力值减益真要挂上时（XBattleLogic.sequence_buff，别的拦截都过了之后）
static func swallows_debuff(logic, u, b, pid: int) -> bool:
	if not deployed(logic, b) or not b.is_alive():
		return false
	var ctx := emit("debuff", logic, {"u": u, "b": b, "pid": pid, "swallow": false})
	_deliver(logic, ctx.logs)
	return bool(ctx.swallow)
