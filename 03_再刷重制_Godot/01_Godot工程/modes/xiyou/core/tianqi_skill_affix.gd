class_name XTianqiSkillAffix
extends RefCounted
## 【cc·天启篇·未经审查】技能等级词条「某人·某招 等级 +1」（T873，方案 v0.3 的 S3；D497、D498、D500）。
## 只管天启篇存档；总开关 ENABLED 默认开（T900）；回退设 false，掷装备、重铸、价钱、等级、存档都走原来那一行。和 S4（11～13 级）要开一起开、要关一起关。
## - 数值都在 affix_table.json 的 skill_level 一节（词条本身、两组层几率、主力权重、位置数、上限、重铸计价）。
##   它不进 XTianqiAffixTable.candidates：只有 roll、fill、重铸 choices 三处用 extend 加进候选，
##   七印原生词条、深渊商人货架、再动／再释放迁移都掷不到，也就没有任何指定它的入口。
## - 一条：{key: "skill_level", tier, grade: "normal", extra: {actor: 角色号, skill: 招的根号}}，掉落时定死。同一件不出同名词条，所以最多一条。
## - 掷人：固定 5 个位置（出战 4＋助力位 1）各 20%，一个人任何时候都不超过 20%。空着的由队里没上场的补，队伍不满 5 人再加角色仓库里的人。
##   还补不上的那份：掉落改掷同层别的特效；重铸从启封能招到的其他角色里补（不然存掉队友只留一个人，洗出他的招就是 5 倍）。
## - 掷招：这个人全部可学的主动招加普攻，没学会的也占位（防止低级角色站助力位缩小招池）；掷到没学会的照给，学会后生效。
##   主力招（爆发、大招、普攻、治疗、复活）权重 3，其余 1。被动、追加招、不涨级的招（渡鸦 10127 起）、等级从来源招读的（宿傩）不进池。
## - 队伍认「上一场打完时」的快照，存在 flags.tianqi.skill_affix；只有能掉三阶装备的层，或自己掉三阶装备的首领，打赢才更新（防止去低层打小怪、打首领换重铸结果）。
##   正在打的这一场够格时，它自己的掉落按场上的队伍掷。还没有快照（旧档、开局）时不认当前队伍，5 份都从启封能招到的角色里补，读档换队结果不变。
## - 等级：实际等级＝练的＋身上点到这招的条数，最多 13；穿在别人身上、借来的招不算，内部结算的追加招留给 S4。

## 总开关
static var ENABLED := true
## 分开关（方案 6.4）：都要总开关开着才算数。ROLL＝掉落和重铸能出；EFFECT＝穿上加等级
static var ROLL := true
static var EFFECT := true

const KEY := "skill_level"
const SECTION := "skill_affix"
const T := preload("res://modes/xiyou/core/tianqi_affix_table.gd")
const ATTACK := 1

static var _pools := {}  # 角色号 → [[根号, 权重]…]


static func conf() -> Dictionary:
	return T.data().get(KEY, {})


static func on(s: XState = null) -> bool:
	return ENABLED and ROLL and XTianqiAffixRoll.on(s) and not conf().is_empty()


static func effect_on(s = null) -> bool:
	return ENABLED and EFFECT and XTianqiAffixBattle.on(s)


static func is_entry(e) -> bool:
	return e is Dictionary and str(e.get("key", "")) == KEY


static func entry_of(item: Dictionary) -> Dictionary:
	for e in XTianqiWeaponAbsorb.entries(item):
		if is_entry(e):
			return e
	return {}


# ---- 掷：几率与候选 ----

## 这一组这一阶的层几率；防具、一二阶、关着时原样返回 odds
static func odds(s: XState, difficulty: String, group: String, tier: int, base: Dictionary) -> Dictionary:
	if tier < int(T.affix(KEY).get("min_tier", 3)) or not on(s):
		return base
	var sp = conf().get("special_odds", {}).get(group, {}).get(difficulty)
	if sp == null:
		return base
	var out := base.duplicate()
	out.special = float(sp)
	out.base = 1.0 - float(sp) - float(base.get("legendary", 0.0))
	return out


## 三个掷的地方把它加进候选（放最后，别的词条次序不变）
static func extend(cands: Array, s: XState, layer: String, tier: int, slot: String, quality: String) -> Array:
	if layer != str(T.affix(KEY).get("layer", "")) or not on(s) or not T.available_for(KEY, tier, slot, quality):
		return cands
	var out := cands.duplicate()
	out.append(KEY)
	return out


## 掷中的键做成一条。掷到它但这一份没人可补时，改从 cands 里掷别的；一条都做不出返回空字典。old＝重铸前的那一条
static func make(key: String, cands: Array, tier: int, quality: String, rng: Callable, s: XState, old := {}) -> Dictionary:
	if key != KEY:
		return XTianqiAffixRoll._entry(key, tier, quality, rng)
	var who := pick(s, rng, old)
	if not who.is_empty():
		return {"key": KEY, "tier": tier, "grade": "normal", "extra": who}
	var rest := cands.filter(func(k): return k != KEY)
	return XTianqiAffixRoll._entry(XTianqiAffixRoll._pick(rest, rng), tier, quality, rng) if not rest.is_empty() else {}


# ---- 掷：人和招 ----

## 这个人的招池 [[根号, 权重]…]：不看学没学会。追加、读别招等级的、只会被强制放出来的（一株莲）不进
static func pool(actor_id: int) -> Array:
	if _pools.has(actor_id):
		return _pools[actor_id]
	var c := conf()
	var main: Array = c.get("main_types", [])
	var heavy := int(c.get("main_weight", 1))
	var out := []
	if not XTianqiSkillLevel.attack_apart(actor_id):
		out.append([ATTACK, heavy])
	for g in XTianqiSkillLevel.actor_groups(actor_id):
		if bool(g.get("only_sub", false)) or g.has("source") or bool(g.get("forced", false)) or XSkillMastery.note_max(int(g.root)) <= 0 or bool(XTianqiSkills.spec(int(g.root)).get("free_action", false)):
			continue
		out.append([int(g.root), heavy if main.has(str(g.type)) else 1])
	_pools[actor_id] = out
	return out


## 掷一个人一招 {actor, skill}；old 给了就是重铸：一定出，而且和原来那条不同。没人可掷返回空字典
static func pick(s: XState, rng: Callable, old := {}) -> Dictionary:
	if s == null:  # T908：没给存档就按当前档（on 也是这样判的），别拿空档去读名单
		s = XState.current
	if not on(s):
		return {}
	var was: Dictionary = old.get("extra", {}) if is_entry(old) else {}
	var r := roster(s)
	var open: bool = is_entry(old) or (r.roster as Array).is_empty()  # 缺的份额由外面的人补满；否则（掉落）缺着，掷到就换别的特效
	var people := []
	var left := 1.0
	for p in shares(r):
		var skills := _rest(int(p[0]), was)
		if not skills.is_empty():
			people.append([p[0], p[1], skills])
			left -= float(p[1])
	if open and left > 0.000001:
		var more := outsiders(s, r).filter(func(id): return not _rest(id, was).is_empty())
		for id in more:
			people.append([id, left / more.size(), _rest(id, was)])
	var hit = _weighted(people, float(rng.call()), 1.0)
	if hit == null:
		return {}
	return {"actor": int(hit[0]), "skill": int(_weighted(hit[2], float(rng.call()))[0])}


## 这个人还能掷的招：去掉原来那一条
static func _rest(actor_id: int, was: Dictionary) -> Array:
	return pool(actor_id).filter(func(x): return actor_id != int(was.get("actor", 0)) or int(x[0]) != int(was.get("skill", 0)))


## 补位池：这个难度能招到、又不在名单里的角色，按编号排好（不看当前队伍，读档换队不变）
static func outsiders(s: XState, r: Dictionary) -> Array:
	var out := []
	if s == null:
		return out
	for ids in XTianqi.pool(str(s.flags.get("tianqi", {}).get("difficulty", ""))).values():
		for id in ids:
			if not out.has(int(id)) and not r.roster.has(int(id)) and not r.bench.has(int(id)) and not pool(int(id)).is_empty():
				out.append(int(id))
	out.sort()
	return out


## 重铸前先问：这一条还有没有别的可换（扣钱之前）
static func can_swap(s: XState, old: Dictionary) -> bool:
	return not pick(s, func(): return 0.0, old).is_empty()


## 按 [_, 权重] 抽一行；total 比权重和大时，多出来的那段抽空（返回 null）
static func _weighted(rows: Array, r: float, total := 0.0):
	var sum := 0.0
	for x in rows:
		sum += float(x[1])
	var left := r * maxf(sum, total)
	for x in rows:
		left -= float(x[1])
		if left < 0.0:
			return x
	return rows[-1] if not rows.is_empty() and sum >= total - 0.000001 else null


## 每个人分到的份额 [[角色号, 份额]…]：在位的各一份（1／位置数），空位平分给没上场的；一个人不超过一份
static func shares(r: Dictionary) -> Array:
	var seats := maxi(1, int(conf().get("seats", 5)))
	var out := []
	for id in r.roster:
		out.append([int(id), 1.0 / seats])
	var bench: Array = r.bench
	var fill := mini(seats - out.size(), bench.size())
	for id in bench if fill > 0 else []:
		out.append([int(id), float(fill) / bench.size() / seats])
	return out


# ---- 队伍快照 ----

static func _now(s: XState) -> Dictionary:
	var up: Array = XTianqiAffixBattle.members(s).map(func(a): return int(a.actor_id))
	var bench := []
	for id in s.party:
		if not up.has(int(id)):
			bench.append(int(id))
	if up.size() + bench.size() < int(conf().get("seats", 5)):  # 队伍不满 5 人：角色仓库里的人也来补
		for id in s.saved_actors:
			if not up.has(int(id)) and not bench.has(int(id)) and not XImportedBalance.is_hidden_actor(int(id)) and not XImportedBalance.is_disabled_actor(int(id)):
				bench.append(int(id))
	bench.sort()
	return {"roster": up, "bench": bench}


## 掷词条、重铸认的队伍；roster 空＝还没有快照
static func roster(s: XState) -> Dictionary:
	var logic = XAlienBattle.active_logic()
	if logic != null and is_same(logic.state, s) and counts(logic):
		return _now(s)
	var kept = XTianqiSave.peek(s, SECTION)
	return kept if kept != null else {"roster": [], "bench": []}  # 还没打过够格的仗（旧档、开局）：不认当前队伍


static func _keep(s: XState) -> void:
	(XTianqiSave.section(s, SECTION) as Dictionary).merge(_now(s), true)


static func fill(d: Dictionary) -> void:
	for k in ["roster", "bench"]:
		if not d.get(k) is Array:
			d[k] = []


## 这一场打赢了更不更新名单：这一层的通用装备够得到三阶，或者这场首领自己掉三阶以上装备。
## 低层首领不算，不然几秒重打一次就能换重铸结果；低层小怪身上零星的高阶稀有件也不算
static func counts(logic) -> bool:
	var f := XDungeon.boss_floor(int(logic.state.map_id))
	if f > 0 and T.tier_of_level(XTianqiDrop.level_of(f)) >= _min_tier():
		return true
	return logic.enemies.any(func(e): return not e.hidden and XTianqiCombat.boss_or(e, XEnemy.boss_id(int(e.enemy_id))) and _boss_gear(logic, e))


static func _min_tier() -> int:
	return int(T.affix(KEY).get("min_tier", 3))


## 这只首领自己的掉落（怪物表里现在真会掉的行，加按敌群挂的）有没有三阶以上装备
static func _boss_gear(logic, e) -> bool:
	return (logic.drop_chances(e) + XTianqiDrop.troop_rows(logic.state, int(e.enemy_id))).any(func(r):
		return int(r.kind) >= 2 and float(r.chance) > 0.0 and XTianqiAffixRoll.tier_of(XGear.template("weapon" if int(r.kind) == 2 else "armor", int(r.id))) >= _min_tier())


## XBattleLogic.grant（打赢、发奖之前）调
static func note_victory(logic) -> void:
	if on(logic.state) and counts(logic):
		_keep(logic.state)


# ---- 重铸计价（XTianqiMoney） ----

## 这件身上有这类词条时，重铸哪一条都按这个阶收钱（不让三阶低价洗完再吸到四阶）
static func price_tier(item: Dictionary, tier: int) -> int:
	return maxi(tier, int(conf().get("price_tier", tier))) if ENABLED and not entry_of(item).is_empty() else tier


## 洗这类词条时难度价格倍数封顶
static func price_mult(entry: Dictionary, mult: float) -> float:
	return minf(mult, float(conf().get("price_mult_cap", mult))) if ENABLED and is_entry(entry) else mult


# ---- 等级 ----

static func top() -> int:
	return int(conf().get("max_level", 13))


## 一人身上点到自己的条数 {根号: 条数}
static func levels(a) -> Dictionary:
	var out := {}
	if not a is XActor or not effect_on():
		return out
	for e in XTianqiAffixBattle._equips(a):
		for x in XTianqiAffixBattle.item_affixes(e):
			if is_entry(x) and int(x.get("extra", {}).get("actor", 0)) == int(a.actor_id):
				var r := int(x.extra.get("skill", 0))
				out[r] = int(out.get(r, 0)) + 1
	return out


## 这一招的实际等级比练的多几级（trained＝练的等级），最多到 13 级
static func bonus(a, skill_id: int, trained: int) -> int:
	return maxi(0, mini(top(), trained + raw_bonus(a, skill_id, trained)) - trained) if ENABLED else 0


## 同上，但不管 13 级封顶（界面写「多出几级」用）
static func raw_bonus(a, skill_id: int, trained: int) -> int:
	if not ENABLED or not a is XActor or not effect_on():
		return 0
	var has := XTianqiAffixBattle.skill_levels(a)
	if has.is_empty() or _borrowed(a, skill_id):
		return 0
	var id := skill_id
	if XGarou.mastery_source != 0 and XSkillMastery.o_garou_borrow and XGarou.own(a):
		id = XGarou.mastery_source  # 追击、反击借主拳
	if XSukuna.own(a):
		id = int(XSukuna.MASTERY_SOURCE.get(id, id))
	if XSkillMastery.note_max(id) <= 0:
		return 0
	var best := trained
	for r in XTianqiSkillLevel.bonus_roots(a, id):  # [[根号, 那一招练的等级]…]；几招共用的追加看几招里最高的
		var lv := int(r[1]) if int(r[1]) >= 0 else trained
		best = maxi(best, lv + int(has.get(int(r[0]), 0)))
	return best - trained


## 异化借来的招（无面、百相）：词条不进
static func _borrowed(a, skill_id: int) -> bool:
	var d := XAlienation.for_actor(a)
	if d.is_empty():
		return false
	if str(d.affix) == "faceless":
		return (d.config.get("pairs", []) as Array).any(func(p): return int(p.get("skillId", 0)) == skill_id)
	return str(d.affix) == "mimic" and (d.get("observed", []) as Array).has(skill_id)


# ---- 文字 ----

static func actor_name(id: int) -> String:
	return str(XDB.rec("Actors", id).get("name", ""))


## 名字里的 {147} 换成那个角色的名字
static func skill_name(actor_id: int, root: int) -> String:
	if root == ATTACK:
		return "普通攻击"
	for g in XTianqiSkillLevel.actor_groups(actor_id):
		if int(g.root) == root:
			var n := str(g.name)
			for m in RegEx.create_from_string("\\{(\\d+)\\}").search_all(n):
				n = n.replace(m.get_string(), actor_name(int(m.get_string(1))))
			return n
	return str(XDB.rec("Skills", root).get("name", ""))


## 点到的人还没学会这一招
static func unlearned(extra: Dictionary) -> bool:
	var s := XState.current
	var id := int(extra.get("actor", 0))
	var root := int(extra.get("skill", 0))
	if not on(s) or root == ATTACK or not s.actors.has(id):
		return false
	var a = s.actors[id]
	return not XTianqiSkillLevel.ids_of(id, root).any(func(k): return a.skill_ids.has(k))


## 说明里这一条写死的是「某人·某招 等级 +1」，还没学会时现补一句（学会了自动没有）
static func decorate(item: Dictionary, desc: String) -> String:
	if not ENABLED or not on():
		return desc
	var e := entry_of(item)
	if e.is_empty():
		return desc
	var plain := XTianqiAffixText.entry_line(e, T.MAX_TIER, false)
	return desc.replace(plain, XTianqiAffixText.entry_line(e, T.MAX_TIER)) if plain != "" else desc
