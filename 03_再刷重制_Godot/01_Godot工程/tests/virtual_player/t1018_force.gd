extends RefCounted
## 【cc·T1018】固定打法（只在台子里用，--force=<函数名>）：同种子比「换成这样打，整场总伤有没有变高」，不改游戏代码。

const HORIZON := 8
const KEEP := 0.95
const MARGIN := 0.1  # 占原选这一动伤害的比例


static func _hurt(rec: Dictionary) -> bool:
	return int(rec.get("damage", {}).get("type", 0)) in [1, 5]


## 只看伤害的短程规划：会的伤害招（TP 不够、冷却中的也算）按 估伤／耗 TP／回 TP／冷却 往后排 HORIZON 动，第一动比原选更划算就换
static func plan(logic, u, skill, target) -> Array:
	var keep := [skill, target]
	if not skill is Dictionary or not _hurt(skill) or not XSmartAI.for_opponent(skill):
		return keep
	var ai := XSmartAI.new(logic, u)
	ai._choose(false, false, true)
	var foes: Array = logic.alive(logic.enemies)
	if foes.is_empty():
		return keep
	var tp0 := float(u.tp)
	var atk := XDB.rec("Skills", int(u.attack_skill_id()))
	var recs := {int(atk.id): atk}
	for s in ai.skill_list():
		if _hurt(s) and int(s.get("occasion", 0)) <= 1 and XSmartAI.for_opponent(s):
			recs[int(s.id)] = s
	var opts := []
	for id in recs:
		var rec: Dictionary = recs[id]
		var cd := int(u.cooldown_left(id))
		u.tp = 100.0
		var ok: bool = cd > 0 or ai.legal(rec, false)
		u.tp = tp0
		if not ok:
			continue
		var ev := ai.valued(rec, false)
		var g := floorf(float(rec.get("tpGain", 0)) * u.tcr) * maxf(1.0, ai.tq_hits(u, rec)) + float(XTianqiSkills.spec(id).get("tp_act", 0))
		opts.append({"id": id, "d": ai.total_damage(ev, foes, ai.directed(rec, false)), "c": float(logic.skill_cost(u, rec).tp), "g": g, "cd": cd, "turns": _turns(u, rec)})
	opts.sort_custom(func(x, y): return x.d > y.d)
	var kept := []
	for o in opts:
		if o.id == int(skill.id) or not kept.any(func(k): return k.d >= o.d and k.c <= o.c and k.g >= o.g and k.cd <= o.cd and k.turns <= o.turns):
			kept.append(o)
	opts = kept.slice(0, 8)
	if OS.get_cmdline_user_args().has("--plan-print"):
		print("PLAN|t%d|tp%d|%s" % [logic.turn, int(tp0), str(opts.map(func(o): return "%d:%dk c%d g%d cd%d/%d" % [o.id, int(o.d / 1000), o.c, o.g, o.cd, o.turns]))])
	var first := -1
	var best := 0.0
	var mine := 0.0
	var pick_d := 0.0
	var memo := {}
	var cds := opts.map(func(o): return o.cd)
	for i in opts.size():
		var o: Dictionary = opts[i]
		if o.cd > 0 or o.c > tp0:
			continue
		var v: float = o.d + KEEP * _walk(opts, _after(opts, cds, i), minf(100.0, tp0 - o.c + o.g), HORIZON - 1, memo)
		if o.id == int(skill.id):
			mine = v
			pick_d = o.d
		if v > best:
			best = v
			first = i
	if first < 0 or mine <= 0.0 or best - mine < MARGIN * pick_d:
		return keep
	return [recs[opts[first].id], target if target != null and target in logic.enemies else foes[0]]


## 这招放完要隔几动：拿替身记一次冷却再读回来
static func _turns(u, rec: Dictionary) -> int:
	var id := int(rec.id)
	var old = u.cooldowns.duplicate()
	u.pay_cooldown(rec)
	var v: int = u.cooldown_left(id)
	u.cooldowns = old
	return maxi(0, v - 1)


static func _after(opts: Array, cds: Array, i: int) -> Array:
	var out := cds.map(func(x): return maxi(0, x - 1))
	out[i] = opts[i].turns
	return out


static func _walk(opts: Array, cds: Array, tp: float, n: int, memo: Dictionary) -> float:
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
		best = maxf(best, o.d + KEEP * _walk(opts, _after(opts, cds, i), minf(100.0, tp - o.c + o.g), n - 1, memo))
	memo[key] = best
	return best


## 攒 TP 变身／开大：招放不出来只因 TP 时，这一动改用不耗 TP 的（普攻）
static func _save_for(logic, u, skill, target, big: int) -> Array:
	var rec := XDB.rec("Skills", big)
	if not skill is Dictionary or not u.skill_ids.has(big) or u.cooldown_left(big) > 0 or int(skill.get("id", 0)) == big:
		return [skill, target]
	var tp0 := float(u.tp)
	u.tp = 100.0
	var ok: bool = logic.can_use(u, rec)
	u.tp = tp0
	if not ok:
		return [skill, target]
	var foes: Array = logic.alive(logic.enemies)
	if tp0 >= float(logic.skill_cost(u, rec).tp):
		return [rec, u if XSmartAI.for_user(rec) else foes[0]]
	if float(logic.skill_cost(u, skill).tp) <= 0.0:
		return [skill, target]
	return [XDB.rec("Skills", int(u.attack_skill_id())), foes[0]]


static func _foe(logic, target):
	return target if target != null and target in logic.enemies and target.is_alive() else logic.alive(logic.enemies)[0]


## 五条悟：领域 → 茈·放（两对以上）→ 赫·最大 → 苍·最大 → 赫，凑两对印放茈
static func gojo(logic, u, skill, target) -> Array:
	if not skill is Dictionary or int(skill.id) == 10637 or not logic.can_use(u, XDB.rec("Skills", 10635)):
		return [skill, target]
	var order := [10642]
	if XGojo.pairs(u) >= 2:
		order += [10641, 10640]
	order += [10639, 10638, 10636]
	for id in order:
		var rec := XDB.rec("Skills", id)
		if u.skill_ids.has(id) and logic.can_use(u, rec):
			return [rec, _foe(logic, target)]
	return [skill, target]


## 米拉：没变身时不花 TP，攒到就变黑龙；变身后黑日焚界好了就放
static func mira(logic, u, skill, target) -> Array:
	var sun := XDB.rec("Skills", 10151)
	if u.skill_ids.has(10151) and logic.can_use(u, sun):
		return [sun, _foe(logic, target)]
	return _save_for(logic, u, skill, target, 10146)


## 宿傩：领域不在时用咒力体术攒到 100 TP 开伏魔御厨子
static func sukuna(logic, u, skill, target) -> Array:
	var gain := XDB.rec("Skills", 10238)
	if XSukuna.active_domain(u) or not skill is Dictionary or not logic.can_use(u, gain):
		return [skill, target]
	var r := _save_for(logic, u, skill, target, 10231)
	return [gain, _foe(logic, target)] if r[0] is Dictionary and int(r[0].id) == int(u.attack_skill_id()) else r


## 屠苏：没有两个以上队友低于 40% 血时，单个首领持锤、多个敌人持剑，每回合放支援，不守在盾里待命
static func tusu(logic, u, skill, target) -> Array:
	if not XBinding.is_bound(u) or logic.alive(logic.actors).filter(func(x): return x.hp / maxf(1.0, x.mhp) < 0.4).size() >= 2:
		return [skill, target]
	var d = XTusu.data(u)
	var cur = d.reserve if d.reserve != null else d.weapon
	var want := "sword" if logic.alive(logic.enemies).size() >= 2 else "hammer"
	if cur != want:
		var sw := XDB.rec("Skills", XTusu.skill_id("yiwu." + want))
		return [sw, null] if logic.can_use(u, sw) else [skill, target]
	var s := XTusu.support_skill(u)
	return [s, XTusu.danger_enemy(logic)] if not s.is_empty() and logic.can_use(u, s) else [skill, target]


## 屠苏人形：不化武，一直放铸锋斩
static func tusu_human(logic, u, skill, target) -> Array:
	var z := XDB.rec("Skills", 10324)
	return [z, _foe(logic, target)] if logic.can_use(u, z) else [skill, target]
