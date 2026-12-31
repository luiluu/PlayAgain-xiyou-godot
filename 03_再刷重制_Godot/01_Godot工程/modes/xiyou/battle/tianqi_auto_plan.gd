class_name XTianqiAutoPlan
extends RefCounted
## 【cc·未经审查】T1018：启封自动战斗「攒大招」。智能选招只看眼前这一动，TP 一够小招就花掉，贵的招永远攒不出来。
## 选完之后再看一眼往后几动：① 几个人有自己的铺垫（五条悟凑印、米拉攒变身）；② 其余的人按 估伤／耗 TP／回 TP／冷却 往后排 HORIZON 动，
## 明显更划算才换。只换「打敌人的伤害招」，原来选的是治疗、护盾、增益、道具、防御时一概不动；队里有人残血、这一下能打死人、敌人快死光时也不动。
## 只在启封（XSmartAI.tq_on）；手动操作不经过这里。回退：ON = false

static var ON := true
static var swapped := 0     # 换过几次招（只给测试和量数台子看）
const HORIZON := 8        # 往后看几动
const KEEP := 0.9         # 每往后一动打的折：TP 会被首领抽走、下一动可能被封，越远越不作数
const WAIT := 3           # 只等这么多动以内攒得到的招（28 层首领一直抽 TP，等 91 TP 的招会一直普攻、手里能放的大招也不放）
const MARGIN := 0.1       # 多出来的总伤至少占原来这一动的比例才换
const WOUNDED := 0.5      # 队友血量（含护盾）低于这个比例就不攒
const MAX_OPTS := 8
## 不进通用规划的人（单人规则照走）：28 层同种子 3 场前后对照，个人或队伍伤害中位低了 3% 以上的 1、26、36、49、60、149；155 没有一场变好、有一场低 38%
const SKIP: Array[int] = [1, 26, 36, 49, 60, 149, 155]
## 没有「TP 不够的招」也往后排的人：金狐的伤害招都不耗 TP，原来给「灵狐之箭」附带的减益加分，总选它、放着估伤更高的「狐火」不用（28 层 5 场对照，个人中位 +19%、队伍 +6%）
const ALWAYS: Array[int] = [98]


## 返回要换成的 {skill, target, prepare}；不换返回 {}
static func pick(ai: XSmartAI, best: Dictionary) -> Dictionary:
	if not ON or not XSmartAI.tq_on() or not (best.get("skill") is Dictionary):
		return {}
	var skill: Dictionary = best.skill
	var foes: Array = ai.context.get("foes", [])
	if foes.is_empty() or XSmartAI.is_item(skill) or not _hurts(skill):
		return {}
	var a: XActor = ai.actor
	if ai.context.friends.any(func(t): return t.is_dead() or (t.hp + ai.shield_points(t)) / maxf(1.0, t.mhp) < WOUNDED):
		return {}
	var now := _est(ai, skill, foes)
	var left := 0.0
	for t in foes:
		var hp: float = t.hp + ai.shield_points(t)
		left += hp
		if ai.expected_damage(a, t, ai.valued(skill, false)) >= hp:
			return {}
	if left <= now * 2.0:
		return {}
	if XGojo.own(a):
		return _gojo(ai, skill, foes)
	if XMira.own(a):
		return _save_for(ai, skill, foes, XMira.LIBERATE)
	if SKIP.has(int(a.actor_id)) or XGarou.own(a) or XToji.own(a) or XTianqiReid.own(a) or XYunshang.own(a) or not XSmartAI.profile(a, skill).is_empty():
		return {}
	return _plan(ai, skill, foes, now)


static func _hurts(rec: Dictionary) -> bool:
	return int(rec.get("damage", {}).get("type", 0)) in [1, 5] and XSmartAI.for_opponent(rec)


static func _est(ai: XSmartAI, rec: Dictionary, foes: Array) -> float:
	return ai.total_damage(ai.valued(rec, false), foes, ai.directed(rec, false)) if int(rec.get("damage", {}).get("type", 0)) in [1, 5] else 0.0


## 换成这一招：目标照智能选招给它挑的那个
static func _use(ai: XSmartAI, rec: Dictionary) -> Dictionary:
	var r := ai.score_candidate(ai.valued(rec, false), false, ai.context, ai.directed(rec, false))
	swapped += 1
	return {"skill": rec, "target": r.get("target"), "prepare": r.get("prepare", Callable())}


static func _known(ai: XSmartAI, id: int) -> Dictionary:
	return XDB.rec("Skills", id) if ai.actor.skill_ids.has(id) else {}


static func _ready(ai: XSmartAI, id: int) -> bool:
	var rec := _known(ai, id)
	return not rec.is_empty() and ai.legal(rec, false)


## 放一次这招回多少 TP（每段各回一次，加上放完固定回的）
static func _gain(ai: XSmartAI, rec: Dictionary) -> float:
	return floorf(float(rec.get("tpGain", 0)) * ai.actor.tcr) * maxf(1.0, ai.tq_hits(ai.actor, rec)) + float(XTianqiSkills.spec(int(rec.id)).get("tp_act", 0))


## 能放的伤害招（含普攻）里，不耗 TP、回 TP 最多的；一样多挑估伤高的
static func _free_hit(ai: XSmartAI, foes: Array) -> Dictionary:
	var out := {}
	var top := [-1.0, 0.0]
	for rec in _hits(ai):
		if float(ai.logic.skill_cost(ai.actor, rec).tp) > 0.0 or not ai.legal(rec, false) or XTianqiSkills.prep_phase(ai.logic, ai.actor, rec) in ["prep", "same"]:
			continue
		var v := [_gain(ai, rec), _est(ai, rec, foes)]
		if v > top:
			top = v
			out = rec
	return out


static func _hits(ai: XSmartAI) -> Array:
	var out := {}
	for s in ai.skill_list() + [XTianqiReid.command_attack(ai.logic, ai.actor)]:
		if int(s.get("damage", {}).get("type", 0)) in [1, 5] and XSmartAI.for_opponent(s) and int(s.get("occasion", 0)) <= 1:
			out[int(s.id)] = s
	return out.values()


## 把 TP 当满的、冷却当好的，这些招里除此之外能放的（封印、形态、条件、魔法都过）。一次改、一次还，只读窗口只作废两回
static func _legal_if_full(ai: XSmartAI, recs: Array) -> Array:
	var a := ai.actor
	var tp := float(a.tp)
	var cds: Dictionary = a.cooldowns
	var warm: Dictionary = a.warmups
	a.tp = a.max_tp()
	a.cooldowns = {}
	a.warmups = {}
	XActor.read_touch()
	var out := recs.filter(func(r): return ai.legal(r, false))
	a.tp = tp
	a.cooldowns = cds
	a.warmups = warm
	XActor.read_touch()
	return out


## 放完这招，自己下一动还剩几动冷却
static func _turns(a: XActor, rec: Dictionary) -> int:
	var old: Dictionary = a.cooldowns
	a.cooldowns = old.duplicate()
	a.pay_cooldown(rec)
	var v := a.cooldown_left(int(rec.id))
	a.cooldowns = old
	return maxi(0, v - 1)


static func _plan(ai: XSmartAI, skill: Dictionary, foes: Array, now: float) -> Dictionary:
	var a := ai.actor
	var tp0 := float(a.tp)
	var cap := float(a.max_tp())
	var hits := _hits(ai).filter(func(r): return int(r.id) == int(skill.id) or (XTianqiSkills.prep_phase(ai.logic, a, r) == "" and XBattleLogic.skill_hp_cost(a, r) <= XBattleLogic.skill_hp_cost(a, skill)))
	var costs := {}
	for r in hits:
		costs[int(r.id)] = float(ai.logic.skill_cost(a, r).tp)
	var always := ALWAYS.has(int(a.actor_id))
	if not always and not costs.values().any(func(c): return c > tp0):  # 没有「TP 不够的招」就没什么可攒，照原来的选
		return {}
	hits = _legal_if_full(ai, hits)
	var gain: float = hits.reduce(func(m, r): return maxf(m, _gain(ai, r) - costs[int(r.id)]), 0.0)
	hits = hits.filter(func(r): return costs[int(r.id)] <= tp0 + gain * WAIT or int(r.id) == int(skill.id))
	if not always and not hits.any(func(r): return costs[int(r.id)] > tp0):
		return {}
	var all := []
	for rec in hits:
		var id := int(rec.id)
		all.append({"rec": rec, "id": id, "d": now if id == int(skill.id) else _est(ai, rec, foes), "c": costs[id], "g": _gain(ai, rec), "cd": a.cooldown_left(id), "turns": _turns(a, rec)})
	all.sort_custom(func(x, y): return x.d > y.d)
	var opts := []
	for o in all:
		if o.id == int(skill.id) or not opts.any(func(k): return k.d >= o.d and k.c <= o.c and k.g >= o.g and k.cd <= o.cd and k.turns <= o.turns):
			opts.append(o)
	if opts.size() > MAX_OPTS:
		opts = opts.filter(func(o): return opts.find(o) < MAX_OPTS or o.id == int(skill.id) or o.c <= 0.0)
	var cds := opts.map(func(o): return o.cd)
	var memo := {}
	var first := {}
	var top := 0.0
	var mine := 0.0
	for i in opts.size():
		var o: Dictionary = opts[i]
		if o.cd > 0 or o.c > tp0:
			continue
		var v: float = o.d + KEEP * _walk(opts, _after(opts, cds, i), minf(cap, tp0 - o.c + o.g), cap, HORIZON - 1, memo)
		if o.id == int(skill.id):
			mine = v
		if v > top:
			top = v
			first = o
	if first.is_empty() or mine <= 0.0 or first.id == int(skill.id) or top - mine < now * MARGIN:
		return {}
	return _use(ai, first.rec)


static func _after(opts: Array, cds: Array, i: int) -> Array:
	var out := cds.map(func(x): return maxi(0, x - 1))
	out[i] = opts[i].turns
	return out


static func _walk(opts: Array, cds: Array, tp: float, cap: float, n: int, memo: Dictionary) -> float:
	if n <= 0:
		return 0.0
	var key := "%d|%d|%s" % [n, int(tp), str(cds)]
	if memo.has(key):
		return memo[key]
	var best := 0.0
	for i in opts.size():
		var o: Dictionary = opts[i]
		if cds[i] > 0 or o.c > tp:
			continue
		best = maxf(best, o.d + KEEP * _walk(opts, _after(opts, cds, i), minf(cap, tp - o.c + o.g), cap, n - 1, memo))
	memo[key] = best
	return best


## 米拉：解放·黑龙只差 TP 时，这一动改放不耗 TP 的；够了就变
static func _save_for(ai: XSmartAI, skill: Dictionary, foes: Array, big: int) -> Dictionary:
	var rec := _known(ai, big)
	if rec.is_empty() or int(skill.id) == big or ai.actor.cooldown_left(big) > 0 or _legal_if_full(ai, [rec]).is_empty():
		return {}
	if ai.legal(rec, false):
		return _use(ai, rec)
	var free := _free_hit(ai, foes)
	return {} if free.is_empty() or int(free.id) == int(skill.id) else _use(ai, free)


## 五条悟：领域 → 茈（两对以上）→ 两招最大出力攒印 → 单个敌人用赫、多个用苍
static func _gojo(ai: XSmartAI, skill: Dictionary, foes: Array) -> Dictionary:
	if not XGojo.TECHNIQUES.has(int(skill.id)) and not _ready(ai, XGojo.BLUE) and not _ready(ai, XGojo.RED):
		return {}
	var one := foes.size() == 1
	var order := [XGojo.DOMAIN]
	if XGojo.pairs(ai.actor) >= 2:
		order.append_array([XGojo.PURPLE_OUT, XGojo.PURPLE_IN])
	order.append_array([XGojo.RED_MAX, XGojo.BLUE_MAX, XGojo.RED, XGojo.BLUE] if one else [XGojo.BLUE_MAX, XGojo.RED_MAX, XGojo.BLUE, XGojo.RED])
	for id in order:
		if _ready(ai, id):
			return {} if id == int(skill.id) else _use(ai, XDB.rec("Skills", id))
	return {}
