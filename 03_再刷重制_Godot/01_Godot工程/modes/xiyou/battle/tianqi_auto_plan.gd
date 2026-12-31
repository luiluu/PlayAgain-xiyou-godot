class_name XTianqiAutoPlan
extends RefCounted
## 【cc·未经审查】T1018：启封自动战斗「攒大招」。智能选招只看眼前这一动，TP 一够小招就花掉，贵的招永远攒不出来。
## 选完之后再看往后几动：按 估伤／耗 TP／回 TP／冷却 排到这场打完（最多 HORIZON 动），明显更划算才换。五条悟另按苍印、赫印排，米拉攒变身。
## 只换「打敌人的伤害招」：原来选的是治疗、护盾、增益、道具、防御时不动；队里有人残血、这一下能打死人、敌人快倒时不动；自己混乱、魅惑时不动；坦克、辅助不动。
## 估伤和目标直接用 _choose 打过分的那些（ai.scored）；缺 TP、在冷却的招一动最多新估 FRESH 个，其余按上次估的数折算；不改角色身上的数，不作废只读窗口。
## 只在启封（XSmartAI.tq_on）；手动操作不经过这里。回退：ON = false

static var ON := true
static var AIMED := true  # 回 TP 按打中几个人算（T1037）；false＝只按段数
static var AID := true  # 换招时算上减益（T1037）；false＝只比伤害
static var swapped := 0     # 换过几次招（只给测试和量数台子看）
const HORIZON := 6        # 最多往后看几动
const KEEP := 0.9         # 每往后一动打的折：TP 会被首领抽走、下一动可能被封，越远越不作数
const WAIT := 3           # 只等这么多动以内攒得到、冷却好的招
const MARGIN := 0.1       # 多出来的总伤至少占原来这一动的比例才换
const WOUNDED := 0.5      # 队友血量（含护盾）低于这个比例就不攒
const SHORT := 3          # 估计剩不到这么多动就不铺垫
const MAX_OPTS := 8       # 一起往后排的招最多几个
const MAX_BLOCKED := 3    # 其中现在放不了的最多几个
const FRESH := 1          # 一动最多给几个现在放不了的招从头估伤（一次要几毫秒），别的用这场里打过分、估过的数折算
const STALE := 6          # 折算的数过这么多回合就轮着重估
const RECENT := 3         # 看最近几回合的实际得失


## 返回要换成的 {skill, target, prepare}；不换返回 {}
static func pick(ai: XSmartAI, best: Dictionary) -> Dictionary:
	if not ON or not XSmartAI.tq_on() or not (best.get("skill") is Dictionary):
		return {}
	var skill: Dictionary = best.skill
	var foes: Array = ai.context.get("foes", [])
	if foes.is_empty() or XSmartAI.is_item(skill) or not _hurts(ai, skill):
		return {}
	var a: XActor = ai.actor
	if str(XTianqiBase.line_data().get("actors", {}).get(str(int(a.actor_id)), {}).get("role", "")) in ["坦克", "辅助"]:
		return {}
	if XConfusion.level(a) >= 2:
		return {}  # 目标由混乱决定，照原来选的放。T1018 试过收着大招改普攻：28 层混乱的场次个人少两成多，撤了
	if float(ai.context.worst) < WOUNDED:
		return {}
	var now := _est(ai, skill, foes)
	if now <= 0.0 or foes.any(func(t): return ai.expected_damage(a, t, ai.valued(skill, false)) >= t.hp + ai.shield_points(t)):
		return {}
	var n := _acts_left(ai, foes, now)
	if n < SHORT:
		return {}
	var ready := _ready(ai, skill)
	if XGojo.own(a):
		return _gojo(ai, skill, foes, now, n, ready)
	if XMira.own(a):
		return _save_for(ai, skill, foes, XMira.LIBERATE, ready)
	if XGarou.own(a) or XToji.own(a) or XTianqiReid.own(a) or XYunshang.own(a) or ready.values().any(func(o): return not XSmartAI.profile(a, o.rec).is_empty()):
		return {}
	return _plan(ai, skill, foes, now, n, ready)


# ---- 最近几回合的实际得失 ----

static func _foe_hp(ai: XSmartAI) -> float:
	var v := 0.0
	for t in ai.context.get("foes", []):
		v += t.hp + ai.shield_points(t)
	return v


## 真正出手前（试算不算）：上回合记的 TP 加上那几动该有的进出，和现在差多少＝被抽走的（负数＝挨打、回合回复多得的）；敌人总血掉了多少＝全队一回合的伤害
static func watch(ai: XSmartAI) -> void:
	if not ON or not XSmartAI.tq_on():
		return
	var a := ai.actor
	var w: Dictionary = ai.logic.auto_seen.get(a, {"turn": -1, "leak": [], "drop": []})
	var gap := int(ai.logic.turn) - int(w.turn)
	if w.turn < 0 or gap > 0:
		if w.turn >= 0:
			w.leak.append((clampf(w.tp + w.net, 0.0, float(a.max_tp())) - a.tp) / gap)
			w.drop.append((w.foe_sum - _foe_hp(ai)) / gap)
			w.leak = w.leak.slice(-RECENT)
			w.drop = w.drop.slice(-RECENT)
		w.turn = int(ai.logic.turn)
		w.tp = float(a.tp)
		w.net = 0.0
		w.foe_sum = _foe_hp(ai)
	ai.logic.auto_seen[a] = w


## 选定之后：记下这一动该有的 TP 进出
static func chosen(ai: XSmartAI, skill) -> void:
	if ON and XSmartAI.tq_on() and ai.logic.auto_seen.has(ai.actor) and skill is Dictionary and not skill.is_empty() and not XSmartAI.is_item(skill):
		var w: Dictionary = ai.logic.auto_seen[ai.actor]
		if not w.has("uses_tp"):  # 没有一招耗 TP 的人不用记账
			w.uses_tp = ai.pool.any(func(s): return _tp(ai, s) > 0.0)
		if w.uses_tp:
			w.net += _gain(ai, skill) - _tp(ai, skill)
			var book := XTianqiRelicFx.ai_book(ai.logic, ai.actor)
			if not book.is_empty():  # T1037：法宝这一动会多回的也算「该有的」，不然下回合又当成行动外的进账，算两遍
				w.net += XTianqiRelicFx.ai_step(book[0], book[1], _act_row(ai, skill))[2]


static func _act_row(ai: XSmartAI, rec: Dictionary) -> Dictionary:
	return {"id": int(rec.id), "c": XTianqiRelicFx.ai_full_tp(ai.logic, ai.actor, rec), "deal": _hurts(ai, rec), "atk": ai.actor.is_attack(rec), "big": XTianqiRelicFx.ai_big(ai.actor, rec)}


static func _recent(ai: XSmartAI, key: String) -> float:
	var rows: Array = ai.logic.auto_seen.get(ai.actor, {}).get(key, [])
	return 0.0 if rows.is_empty() else float(rows.reduce(func(x, y): return x + y, 0.0)) / rows.size()


## 这场本人大约还能出手几次（连这一动）：敌人剩的总血 ÷ 全队最近每回合打掉的；第一回合没有记录，按人人都打本人这么多估
static func _acts_left(ai: XSmartAI, _foes: Array, now: float) -> int:
	var rate := _recent(ai, "drop")
	if rate <= 0.0:
		rate = now * ai.context.friends.filter(func(t): return t.is_alive()).size()
	return clampi(floori(_foe_hp(ai) / maxf(rate, now)), 1, HORIZON)


# ---- 一招的数 ----

static func _hurts(ai: XSmartAI, rec: Dictionary) -> bool:
	return int(rec.get("damage", {}).get("type", 0)) in [1, 5] and XSmartAI.for_opponent(ai.directed(rec, false))


static func _est(ai: XSmartAI, rec: Dictionary, foes: Array) -> float:
	var v := ai.total_damage(ai.valued(rec, false), foes, ai.directed(rec, false))
	if v > 0.0 and XZhenhuo.marks_new(ai.logic, ai.actor, rec, foes[0]):  # 至尊宝：挂上印记，下一次火焰招必有追击
		v += ai.expected_damage(ai.actor, foes[0], XDB.rec("Skills", XZhenhuo.CHASE)) * XZhenhuo.scale_of(ai.actor)
	return v


static func _tp(ai: XSmartAI, rec: Dictionary) -> float:
	if not ai.tp_costs.has(int(rec.id)):
		ai.tp_costs[int(rec.id)] = float(ai.logic.skill_cost(ai.actor, rec).tp)
	return ai.tp_costs[int(rec.id)]


## 一段打几个人（T1037）：每打中一个回一次 TP。随机目标按抽几个，全体按还站着几个，单体招里带全体段的按比例
static func _aimed(ai: XSmartAI, rec: Dictionary) -> float:
	if not AIMED:
		return 1.0
	var d := ai.directed(rec, false)
	if XSmartAI.for_random(d):
		return maxf(1.0, XSmartAI.num_targets(d))
	var foes: int = ai.logic.alive(ai.logic.enemies).size() if XSmartAI.for_opponent(d) else 1
	return maxf(1.0, foes if XSmartAI.for_all(d) else 1.0 + ai.seq_all_ratio(ai.actor, rec) * (foes - 1))


## 放一次这招回多少 TP（每段每打中一个人各回一次，加上放完固定回的；tp_once 的整招只回一次）
static func _gain(ai: XSmartAI, rec: Dictionary) -> float:
	var sp := XTianqiSkills.spec(int(rec.id))
	var one := floorf(float(rec.get("tpGain", 0)) * ai.actor.tcr)
	if one != 0.0 and not bool(sp.get("tp_once", false)):
		one *= maxf(1.0, ai.tq_hits(ai.actor, rec)) * _aimed(ai, rec)
	return one + float(sp.get("tp_act", 0))


## 这一动能换过去的伤害招 {id: {rec, r}}：选招打过分、分数没被压成 0（莉娜燃血的先后、陈留凝神都在那边扣掉了）、单体招有目标、不多付血
static func _ready(ai: XSmartAI, skill: Dictionary) -> Dictionary:
	var out := {}
	var blood := XBattleLogic.skill_hp_cost(ai.actor, skill)
	for row in ai.scored:
		var rec: Dictionary = row.c.rec
		if row.c.item or not _hurts(ai, rec):
			continue
		if int(rec.id) != int(skill.id) and (float(row.r.score) <= 0.0 or (XSmartAI.scope_of(row.c.dir) == 1 and row.r.get("target") == null) \
				or XBattleLogic.skill_hp_cost(ai.actor, rec) > blood or XTianqiSkills.prep_phase(ai.logic, ai.actor, rec) != ""):
			continue
		out[int(rec.id)] = {"rec": rec, "r": row.r}
	return out


static func _use(o: Dictionary) -> Dictionary:
	swapped += 1
	return {"skill": o.rec, "target": o.r.get("target"), "prepare": o.r.get("prepare", Callable())}


## 只差 TP 或冷却、别的都满足（封印、形态、条件、魔法）
static func _legal_if_full(ai: XSmartAI, rec: Dictionary) -> bool:
	ai.logic.plan_full = true
	var ok := ai.legal(rec, false)
	ai.logic.plan_full = false
	return ok


## 放完这招，自己下一动还剩几动冷却
static func _turns(a: XActor, rec: Dictionary) -> int:
	var old: Dictionary = a.cooldowns
	a.cooldowns = old.duplicate()
	a.pay_cooldown(rec)
	var v := a.cooldown_left(int(rec.id))
	a.cooldowns = old
	return maxi(0, v - 1)


## 攒到 cost 要几动：每动净回 net（现在放得出的招里最多的，已扣掉最近被抽走的）；攒不到＝很大的数
static func _wait(cost: float, tp: float, net: float) -> int:
	return 0 if cost <= tp else (99 if net <= 0.0 else ceili((cost - tp) / net))


# ---- 通用：往后排几动 ----

static func _row(ai: XSmartAI, rec: Dictionary, d: float) -> Dictionary:
	return {"rec": rec, "id": int(rec.id), "d": d, "aid": 0.0, "c": _tp(ai, rec), "g": _gain(ai, rec), "cd": ai.actor.cooldown_left(int(rec.id)), "turns": _turns(ai.actor, rec)}


## 现在放不了的招估多少伤：[招, 伤害]。这场里放得了的时候打过分、或者前几动估过的，按普攻伤害的变化折算；没估过的、最旧的一动只重估 FRESH 个
static func _known(ai: XSmartAI, waits: Array, foes: Array, ready: Dictionary, atk: Dictionary) -> Array:
	var seen: Dictionary = ai.logic.auto_seen.get(ai.actor, {}).get_or_add("est", {})
	var turn := int(ai.logic.turn)
	var side := foes.size() * 100000  # 敌人个数变了，全体招和单体招的比例就变了，分开记
	var base := _est(ai, atk, foes) if ready.has(int(atk.id)) else 0.0
	for o in ready.values():
		seen[side + int(o.rec.id)] = [_est(ai, o.rec, foes), base, turn]
	var age := func(s): return turn - int(seen[side + int(s.id)][2]) if seen.has(side + int(s.id)) else 999
	var old := waits.filter(func(s): return age.call(s) >= STALE)
	old.sort_custom(func(x, y): return age.call(x) > age.call(y))  # 都没估过的按原来的次序：贵的在前
	for s in old.slice(0, FRESH):
		seen[side + int(s.id)] = [_est(ai, s, foes), base, turn]
	return waits.filter(func(s): return seen.has(side + int(s.id))).map(func(s):
		var e: Array = seen[side + int(s.id)]
		return [s, e[0] * (base / e[1] if base > 0.0 and e[1] > 0.0 else 1.0)])


static func _plan(ai: XSmartAI, skill: Dictionary, foes: Array, now: float, n: int, ready: Dictionary) -> Dictionary:
	var a := ai.actor
	var tp0 := float(a.tp)
	var leak := _recent(ai, "leak")
	var atk := XTianqiReid.command_attack(ai.logic, a)
	var far := mini(WAIT, n - 1)
	var blood := XBattleLogic.skill_hp_cost(a, skill)
	var book := XTianqiRelicFx.ai_book(ai.logic, a)  # T1037：法宝攒次数省 TP、多回 TP、减冷却的账
	var waits := []  # [招, 耗 TP]
	for s in ai.pool + [atk]:
		if ready.has(int(s.id)) or not int(s.get("damage", {}).get("type", 0)) in [1, 5] or int(s.get("occasion", 0)) > 1:
			continue
		var cd := a.cooldown_left(int(s.id))
		if cd <= far and (cd > 0 or _tp(ai, s) > tp0):
			waits.append([s, _tp(ai, s)])
	var paid := ready.values().any(func(o): return _tp(ai, o.rec) > 0.0)
	if waits.is_empty() and (paid or ready.size() < 2):  # 没有要等的招、又有耗 TP 的招（或只有这一招能放）：照原来的选。伤害招都不耗 TP 的人（金狐）没有攒的事，直接比估伤
		return {}
	var free := {}  # 净回 TP 最多的
	for o in ready.values():
		var v := _gain(ai, o.rec) - _tp(ai, o.rec)
		if free.is_empty() or v > free.v:
			free = {"id": int(o.rec.id), "v": v}
	var net: float = free.v - leak
	waits = waits.filter(func(w): return _wait(XTianqiRelicFx.ai_soon(book, w[0], a, w[1], far), tp0, net) <= far)
	waits.sort_custom(func(x, y): return x[1] > y[1])  # 贵的在前；问「TP 够了能不能放」要走一整串条件，问够 MAX_BLOCKED 个就停
	var asked := waits
	waits = []
	for w in asked:
		if waits.size() < MAX_BLOCKED and _hurts(ai, w[0]) and XBattleLogic.skill_hp_cost(a, w[0]) <= blood and XTianqiSkills.prep_phase(ai.logic, a, w[0]) == "" and _legal_if_full(ai, w[0]):
			waits.append(w)
	if waits.is_empty() and (paid or ready.size() < 2):
		return {}
	var known := _known(ai, waits.map(func(w): return w[0]), foes, ready, atk)
	if known.is_empty() and (paid or ready.size() < 2):
		return {}
	var all := ready.values().map(func(o): return _row(ai, o.rec, now if int(o.rec.id) == int(skill.id) else _est(ai, o.rec, foes)))
	# T1037：原来选的招顺手挂减益的，折成伤害（打分里减益占几成，就按几成折），免得被纯伤害招换掉。别的招的减益最多抵到一样多：打分时已经比过减益，不为减益换招。
	# 只算现在这一动：挂上以后同一个减益不再给分
	var aid: float = now * float(ready[int(skill.id)].r.get("aid", 0.0)) if AID and ready.has(int(skill.id)) else 0.0
	for o in all:
		o.aid = minf(aid, o.d * float(ready[o.id].r.get("aid", 0.0)))
	all.append_array(known.map(func(w): return _row(ai, w[0], w[1])))
	all.sort_custom(func(x, y): return x.d > y.d)
	var opts := all.filter(func(o): return o.id == int(skill.id) or o.id == free.id)
	for o in all:
		if opts.size() >= MAX_OPTS:
			break
		if not opts.has(o) and not opts.any(func(k): return k.d >= o.d and k.d + k.aid >= o.d + o.aid and k.c <= o.c and k.g >= o.g and k.cd <= o.cd and k.turns <= o.turns):
			opts.append(o)
	var cds := opts.map(func(o): return o.cd)
	var acts := [] if book.is_empty() else opts.map(func(o): return _act_row(ai, o.rec))
	var env := {"opts": opts, "cap": float(a.max_tp()), "leak": leak, "memo": {}, "kind": book[0] if not book.is_empty() else "", "acts": acts}
	var first := {}
	var top := 0.0
	var mine := 0.0
	for i in opts.size():
		var o: Dictionary = opts[i]
		if not ready.has(o.id):
			continue
		var v: float = o.d + o.aid
		if env.kind == "":
			v += KEEP * _walk(env, _after(opts, cds, i), _tp_next(env, tp0, o), n - 1)
		else:
			var s := XTianqiRelicFx.ai_step(env.kind, book[1], acts[i])
			v += KEEP * _walk_book(env, _cut(env, _after(opts, cds, i), s[3]), _tp_after(env, tp0, s[1], o.g + s[2]), n - 1, s[0])
		if o.id == int(skill.id):
			mine = v
		if v > top:
			top = v
			first = o
	if first.is_empty() or first.id == int(skill.id) or top - mine < now * MARGIN:
		return {}
	return _use(ready[first.id])


static func _tp_next(env: Dictionary, tp: float, o: Dictionary) -> float:
	return clampf(minf(env.cap, tp - o.c + o.g) - env.leak, 0.0, env.cap)


static func _after(opts: Array, cds: Array, i: int) -> Array:
	var out := cds.map(func(x): return maxi(0, x - 1))
	out[i] = opts[i].turns
	return out


static func _walk(env: Dictionary, cds: Array, tp: float, n: int) -> float:
	if n <= 0:
		return 0.0
	var key := int(tp) * 16 + n
	for x in cds:
		key = key * 16 + mini(x, n)  # 冷却比剩的动数还长都一样
	if env.memo.has(key):
		return env.memo[key]
	var best := 0.0
	for i in env.opts.size():
		var o: Dictionary = env.opts[i]
		if cds[i] <= 0 and o.c <= tp:
			best = maxf(best, o.d + KEEP * _walk(env, _after(env.opts, cds, i), _tp_next(env, tp, o), n - 1))
	env.memo[key] = best
	return best


static func _tp_after(env: Dictionary, tp: float, cost: float, gain: float) -> float:
	return clampf(minf(env.cap, tp - cost + gain) - env.leak, 0.0, env.cap)


static func _cut(env: Dictionary, cds: Array, by: int) -> Array:
	if by > 0:
		for i in cds.size():
			if XTianqiRelicFx.SPELL_ULT.has(env.opts[i].id):
				cds[i] = maxi(0, cds[i] - by)
	return cds


## 同 _walk，多带一本法宝攒次数的账（T1037）
static func _walk_book(env: Dictionary, cds: Array, tp: float, n: int, st) -> float:
	if n <= 0:
		return 0.0
	var key := int(tp) * 16 + n
	for x in cds:
		key = key * 16 + mini(x, n)
	var memo: Dictionary = env.memo.get_or_add(st, {})  # 每种账各记一本，键同 _walk
	if memo.has(key):
		return memo[key]
	var best := 0.0
	for i in env.opts.size():
		var o: Dictionary = env.opts[i]
		if cds[i] > 0:
			continue
		var s := XTianqiRelicFx.ai_step(env.kind, st, env.acts[i])
		if s[1] <= tp:
			best = maxf(best, o.d + KEEP * _walk_book(env, _cut(env, _after(env.opts, cds, i), s[3]), _tp_after(env, tp, s[1], o.g + s[2]), n - 1, s[0]))
	memo[key] = best
	return best


# ---- 米拉 ----

## 解放·黑龙只差 TP、WAIT 动以内攒得到时，这一动改放净回 TP 最多的；够了就变
static func _save_for(ai: XSmartAI, skill: Dictionary, foes: Array, big: int, ready: Dictionary) -> Dictionary:
	var a := ai.actor
	if not a.skill_ids.has(big) or int(skill.id) == big or a.cooldown_left(big) > 0:
		return {}
	for row in ai.scored:
		if int(row.c.rec.id) == big:
			return _use({"rec": row.c.rec, "r": row.r})
	var rec := XDB.rec("Skills", big)
	var free := {}
	var top := [-INF, 0.0]
	for o in ready.values():
		var v := [_gain(ai, o.rec) - _tp(ai, o.rec), _est(ai, o.rec, foes)]
		if v > top:
			top = v
			free = o
	if free.is_empty() or int(free.rec.id) == int(skill.id) or _wait(_tp(ai, rec), float(a.tp), top[0] - _recent(ai, "leak")) > WAIT or not _legal_if_full(ai, rec):
		return {}
	return _use(free)


# ---- 五条悟 ----

## 按苍印、赫印、上一术式、冷却往后排：哪种先后打得多就走哪种（单个敌人自然是先苍后赫放「放」，多个是先赫后苍放「收」）。普通的苍、赫不连着放同一色：
## 连放要付魔法，另一色的印也永远是 0
const GOJO: Array[int] = [XGojo.BLUE, XGojo.RED, XGojo.BLUE_MAX, XGojo.RED_MAX, XGojo.DOMAIN, XGojo.PURPLE_IN, XGojo.PURPLE_OUT]
const GOJO_AHEAD := 6  # 两轮「攒印→茈」够看出先后


static func _gojo(ai: XSmartAI, skill: Dictionary, foes: Array, now: float, n: int, ready: Dictionary) -> Dictionary:
	var a := ai.actor
	var d := XGojo.temp(a)
	var est := {}
	n = mini(n, GOJO_AHEAD)
	for id in [XGojo.BLUE, XGojo.RED, XGojo.BLUE_MAX, XGojo.RED_MAX, XGojo.DOMAIN]:
		if a.skill_ids.has(id) and (ready.has(id) or _legal_if_full(ai, XDB.rec("Skills", id))):
			est[id] = _est(ai, XDB.rec("Skills", id), foes)
	var keep := [d.blue, d.red, ai._view]
	d.blue = XGojo.MARK_CAP
	d.red = XGojo.MARK_CAP
	ai._views += 1
	ai._view = ai._views  # 估伤缓存另记一份，不和按现在的印估的混
	for id in ([XGojo.PURPLE_OUT] if foes.size() == 1 else [XGojo.PURPLE_IN, XGojo.PURPLE_OUT]):  # 单个敌人不走「收」：系数只有「放」的三分之二
		if a.skill_ids.has(id):
			var rows: Array = XTianqiSkills.spec(id).get("gojo_pairs", [])
			var full := _est(ai, XDB.rec("Skills", id), foes)
			est[id] = [0.0] + range(1, XGojo.MARK_CAP + 1).map(func(k): return full * float(rows[mini(XTianqiSkillPeak.pairs(a, id, k, rows.size()), rows.size()) - 1]) / float(rows[-1]))
	d.blue = keep[0]
	d.red = keep[1]
	ai._view = keep[2]
	var env := {"back": int(XGojo.wears_blindfold(a)), "adv": int(XGojo.knows(a, XGojo.ADV[3])), "hit": GOJO.map(func(id): return est.get(id, 0.0)), "turns": GOJO.map(func(id): return _turns(a, XDB.rec("Skills", id)) if id in [XGojo.BLUE_MAX, XGojo.RED_MAX, XGojo.DOMAIN] else 0), "memo": {}}
	var last := ["", "blue", "red"].find(str(d.last))
	var st := [int(d.blue), int(d.red), last, a.cooldown_left(XGojo.BLUE_MAX), a.cooldown_left(XGojo.RED_MAX), a.cooldown_left(XGojo.DOMAIN), int(d.domain)]
	var first := 0
	var top := 0.0
	var mine := now + KEEP * _gojo_walk(env, _gojo_next(env, st, GOJO.find(int(skill.id))), n - 1)
	for k in GOJO.size():
		var hit := _gojo_hit(env, st, k)
		if hit <= 0.0 or not ready.has(GOJO[k]):
			continue
		var v := hit + KEEP * _gojo_walk(env, _gojo_next(env, st, k), n - 1)
		if v > top:
			top = v
			first = GOJO[k]
	return {} if first == 0 or first == int(skill.id) or top - mine < now * MARGIN else _use(ready[first])


## 现在这个样子放第 k 招打多少；放不了＝0。st：苍印、赫印、上一术式（0 没有／1 苍／2 赫）、苍最大／赫最大／领域的冷却、领域剩几回合
static func _gojo_hit(env: Dictionary, st: Array, k: int) -> float:
	match k:
		0: return env.hit[0] if st[2] != 1 else 0.0
		1: return env.hit[1] if st[2] != 2 else 0.0
		2: return env.hit[2] if st[3] <= 0 else 0.0
		3: return env.hit[3] if st[4] <= 0 else 0.0
		4: return env.hit[4] if st[5] <= 0 and st[6] <= 0 else 0.0
		_: return env.hit[k][mini(st[0], st[1])] if env.hit[k] is Array and (st[2] == 1) == (k == 5) else 0.0


## 放完第 k 招（-1＝别的招）、到自己下一动时的样子
static func _gojo_next(env: Dictionary, st: Array, k: int) -> Array:
	var b: int = st[0]
	var r: int = st[1]
	var side := int(st[6] > 0)
	var out := [0, 0, st[2], maxi(0, st[3] - 1), maxi(0, st[4] - 1), maxi(0, st[5] - 1), maxi(0, st[6] - 1)]
	match k:
		0, 2:
			b += 1 + int(k == 2)
			r += side
			out[2] = 1
		1, 3:
			r += 1 + int(k == 3)
			b += side
			out[2] = 2
		4:
			b += env.adv
			r += env.adv
			out[6] = XGojo.DOMAIN_TURNS - 1
		5, 6:
			b = env.back
			r = env.back
	if k in [2, 3, 4]:
		out[k + 1] = env.turns[k]
	out[0] = mini(b, XGojo.MARK_CAP)
	out[1] = mini(r, XGojo.MARK_CAP)
	return out


static func _gojo_walk(env: Dictionary, st: Array, n: int) -> float:
	if n <= 0:
		return 0.0
	var key: int = ((((((st[0] * 4 + st[1]) * 3 + st[2]) * 8 + mini(st[3], n)) * 8 + mini(st[4], n)) * 8 + mini(st[5], n)) * 8 + st[6]) * 16 + n  # 冷却比剩的动数还长都一样
	if env.memo.has(key):
		return env.memo[key]
	var best := 0.0
	for k in GOJO.size():
		var hit := _gojo_hit(env, st, k)
		if hit > 0.0:
			best = maxf(best, hit + KEEP * _gojo_walk(env, _gojo_next(env, st, k), n - 1))
	env.memo[key] = best
	return best
