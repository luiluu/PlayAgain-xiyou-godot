class_name XTianqiSkillPeak
extends RefCounted
## 【cc·天启篇·未经审查】技能 11～13 级和 13 级新效果（T884，方案 v0.3 的 S4；D498、D500、D503）。
## 只管天启篇存档里的我方角色；总开关 ENABLED 默认开（T900）；回退设 false，每一处都走原来那一行。和 S3（XTianqiSkillAffix）要开一起开、要关一起关。
## 数都在 tianqi_data/skill_peak.json；一招归哪类读 XTianqiSkillLevel.type_of。普攻的等级和守势归 XTianqiAttackLine（T881），这里只让普攻吃余势。
## - 等级（LEVELS）：出伤的招 11～13 级每级 +10%（按 0 级底数）。没学在身上、内部结算的追加招 10 级以内照旧不加，只吃本招 10 级以上那几级；
##   按施加者能力算的持续伤害同样只吃 10 级以上那几级（用施放时的等级），按生命上限掉的不跟。
## - 13 级新效果（EFFECTS）：余势（爆发、大招 → 下一次主动常规招或普攻）、孤敌、破绽先手、熟手，都乘在「等级」这一层，一次出手只取最高一样；
##   盈护（溢出治疗变盾）、绵长（名单内状态 +1 回合）、茈多算一对、天籁冷却 −1。
##   只认主动帧：XBattleLogic 主行动那一次 execute 从付完费到执行完。追击、反击、再次释放、追加释放、强制行动都不在帧里，不给也不吃。
## - 护盾招（T887）：给盾的功能招 11 级起每级盾量 +5%（SUPPORT）；13 级计回合的盾多持续 1 回合，不计回合的盾量再 +10%（EFFECTS）。
##   这两样挂在给盾的地方，不分主动帧：不会被别的招借走，也不会循环。
## - 治疗和增益（SUPPORT）：治疗、复活、功能招省消耗；治疗量、复活生命按级加；没有消耗的功能招每 2 级多回 1 TP。
## 本场的东西（余势、放过几次、状态是几级挂的）记在这一场的战斗逻辑上，换一场自然清零，不进存档。

const PATH := "res://modes/xiyou/tianqi_data/skill_peak.json"
const META := "xpeak"
const HEAL := "治疗"
const REVIVE := "复活"
const FUNCTION := "功能"
const ATTACK_TYPE := "普攻"

## 总开关
static var ENABLED := true
## 分开关（方案 6.4）：都要总开关开着才算数
static var LEVELS := true
static var EFFECTS := true
static var SUPPORT := true

static var _conf := {}
static var _loaded := false


static func conf() -> Dictionary:
	if not _loaded:
		_loaded = true
		if not XDataFile.missing(PATH):  # 发行包里没有
			var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
			if d is Dictionary:
				_conf = d
			else:
				push_error("XTianqiSkillPeak: 读不了 " + PATH)
	return _conf


static func on(s = null) -> bool:
	return ENABLED and XTianqiSkills.mastery_on(s) and not conf().is_empty()


## 要不要记「状态是几级挂的」：技能 11～13 级或普攻等级（T881）有一个开着就记
static func _marks() -> bool:
	return ENABLED or XTianqiAttackLine.LEVEL


static func effects_on() -> bool:
	return EFFECTS and on()


static func support_on() -> bool:
	return SUPPORT and on()


## 这一招的用途（治疗／复活／功能，其余是伤害招的档次）。要不要省消耗、算不算功能招、给不给盾都从这里问。
## T897 合进 main 后换成 XTianqiSkillCategory.role_of（heal／revive／support／damage），只改这一处
static func role_of(a, skill_id: int) -> String:
	return XTianqiSkillLevel.type_of(a, skill_id)


static func _is_skill(skill) -> bool:
	return skill is Dictionary and skill.has("id") and not XBattleLogic.is_item(skill)


# ---- 等级 ----

## 这一招算到 10 级以上几级（0～3）；内部结算的追加招读本招的
static func over(a, skill_id: int) -> int:
	if not a is XActor or not on():
		return 0
	var lv := 0
	for id in _sources(a, skill_id):
		lv = maxi(lv, XSkillMastery.actual(a, id, true))
	return clampi(lv - int(conf().train_max), 0, int(conf().max_level) - int(conf().train_max))


## 等级从哪几招读：一般就是自己；没学在身上的追加招读本招（几招共用的读那几招）
static func _sources(a, skill_id: int) -> Array:
	var e := XTianqiSkillLevel.entry(a, skill_id)
	if not XTianqiSkillLevel.is_internal(a, skill_id):
		return [skill_id]
	var parents: Array = XTianqiSkillLevel.row(a, int(e[0])).get("parents", [])
	return (parents if not parents.is_empty() else [int(e[0])]).filter(func(p): return int(p) != XTianqiSkillLevel.ATTACK)


static func _full(a, skill_id: int) -> bool:
	return over(a, skill_id) >= int(conf().max_level) - int(conf().train_max)


## 有没有自己的 13 级新效果：无限成长的角色不给，等级从来源招读的不重复给
static func _own_effect(a, skill_id: int) -> bool:
	return _may_effect(a, skill_id) and _full(a, skill_id)


static func _may_effect(a, skill_id: int) -> bool:
	return not (conf().no_effect as Array).has(float(a.actor_id)) and not XTianqiSkillLevel.row(a, XTianqiSkillLevel.root(a, skill_id)).has("source")


## T897：启封下问「是不是治疗／复活／辅助」改问用途（XTianqiSkillCategory.role_of），
## 仅认 skill_groups 内的有级招（防止表外 0 耗切形态招误触无耗回 TP）；关开关或西游档回退内部 type。
static func _is_grouped_role(a, skill_id: int, role_key: String, legacy_type: String, s = null) -> bool:
	var t := XTianqiSkillLevel.type_of(a, skill_id)
	if t == "":
		return false
	if XTianqiSkillCategory.on(s):
		return XTianqiSkillCategory.role_of(a, skill_id) == role_key
	return t == legacy_type


## 这一招到 13 级会得到哪一样（界面用，不看现在几级）；没有返回 ""
## T897：13 级极限效果仍按用途走——治疗＝盈护，辅助＝绵长／冷却／再省耗，复活照旧；
## 治疗／复活／辅助的玄技、天技绝不给伤害余势（carry），治疗／辅助凡技绝不给伤害凡技极限。
static func effect_kind(a, skill_id: int) -> String:
	if not a is XActor or not effects_on() or not _may_effect(a, skill_id):
		return ""
	var key := str(skill_id)
	if conf().pairs.has(key):
		return "pairs"
	if conf().cooldown.has(key):
		return "cooldown"
	if conf().extend.has(key):
		return "extend"
	if _is_grouped_role(a, skill_id, "heal", HEAL):
		return "overheal"
	if shield_kind(a, skill_id) != "":
		return "shield_" + shield_kind(a, skill_id)
	var type := XTianqiSkillLevel.type_of(a, skill_id)
	if XTianqiSkillCategory.on() and XTianqiSkillCategory.role_of(a, skill_id) != "damage":
		return ""
	if conf().carry.has(type):
		return "carry"
	return {"常规·全体": "lone_foe", "常规·多段或随机": "opener", "常规·单体": "practice"}.get(type, "")


## XSkillMastery.damage：initial 乘等级。lv＝这一次读到的实际等级（云裳的派生伤害会临时换）
static func mastered(item: Dictionary, a, initial: float, lv: int) -> float:
	var out := XTianqiSkills.mastery_damage(initial, lv)
	if not LEVELS or not a is XActor or not on():
		return out
	var id := int(item.id)
	if not (conf().damage_types as Array).has(XTianqiSkillLevel.type_of(a, id)):
		return out
	var top := int(conf().train_max)
	var n := over(a, id) if XTianqiSkillLevel.is_internal(a, id) else clampi(lv - top, 0, int(conf().max_level) - top)
	return out + initial * float(conf().damage_per_level) * n


# ---- 主动帧 ----

static func _store(logic) -> Dictionary:
	if not logic.has_meta(META):
		logic.set_meta(META, {"frame": {}, "carry": {}, "casts": {}, "states": {}})
	return logic.get_meta(META)


static func _peek(logic) -> Dictionary:
	return logic.get_meta(META) if logic != null and logic.has_meta(META) else {}


## 这一招是否属于吃／消耗「余势」（极限加伤）的类别：
## T897（D516）：写「下次凡技或普攻伤害 +40%」只认伤害招——普攻或伤害凡技才吃并消耗，
## 放治疗凡技、辅助凡技时不生效也不消耗。
static func _takes_carry(u, skill: Dictionary, type: String, logic = null) -> bool:
	var st = logic.state if logic != null else null
	if XTianqiSkillCategory.on(st):
		var sid := int(skill.id)
		if XTianqiSkillCategory.is_followup_sub(u, sid):
			return false
		if u.is_attack(skill) or XTianqiSkillCategory.tier_of(u, sid) == "basic":
			return true
		return XTianqiSkillCategory.tier_of(u, sid) == "fanji" and XTianqiSkillCategory.role_of(u, sid) == "damage"
	return (conf().carry_types as Array).has(type)


## 这一招此刻出手吃到什么：flat＝整招都乘的，opener＝第一段另有破绽先手
static func _plan(logic, u, skill: Dictionary) -> Dictionary:
	var id := int(skill.id)
	var type: String = ATTACK_TYPE if u.is_attack(skill) else XTianqiSkillLevel.type_of(u, id)
	var out := {"type": type, "flat": 0.0, "opener": false}
	var st := _peek(logic)
	if _takes_carry(u, skill, type, logic):
		out.flat = float((st.get("carry", {}) as Dictionary).get(u, 0.0))
	if not _own_effect(u, id):
		return out
	match type:
		"常规·全体":
			if logic.alive(logic.enemies).filter(func(e): return not e.hidden).size() == 1:
				out.flat = maxf(out.flat, float(conf().lone_foe))
		"常规·多段或随机":
			out.opener = true
		"常规·单体":
			var n := int(((st.get("casts", {}) as Dictionary).get(u, {}) as Dictionary).get(XTianqiSkillLevel.root(u, id), 0))
			out.flat = maxf(out.flat, minf(float(conf().practice.cap), n * float(conf().practice.step)))
	return out


## 主行动付完费、确实要出手时开帧（XBattleLogic._execute_body）。余势在这里用掉：打空也算用了
static func begin(logic, u, skill, primary: bool) -> void:
	if not primary or not u is XActor or not (on(logic.state) or XTianqiAttackLine.level_on()):  # 只开普攻等级（T881）也开帧：结算外面挂的状态靠它认招，新效果照旧不给
		return
	var st := _store(logic)
	st.frame = {}
	if not _is_skill(skill) or int(skill.id) == XBattleLogic.GUARD_SKILL:
		return
	var id := int(skill.id)
	var root := XTianqiSkillLevel.root(u, id)
	var f := {"u": u, "skill": skill, "root": root, "depth": logic._exec_depth, "hits": {}, "total": 0, "first": false, "give": 0.0}
	if EFFECTS and on(logic.state):
		f.merge(_plan(logic, u, skill))
		if _takes_carry(u, skill, str(f.type), logic):
			st.carry.erase(u)
		elif conf().carry.has(f.type) and _own_effect(u, id) and not conf().pairs.has(str(id)):
			f.give = float(conf().carry[f.type])
	var casts: Dictionary = st.casts.get(u, {})
	casts[root] = int(casts.get(root, 0)) + 1
	st.casts[u] = casts
	st.frame = f


## 主行动执行完收帧（XBattleLogic._act_body，追击、反击、再次释放都在这之后）：给余势、没有消耗的功能招回 TP
static func end(logic, u) -> void:
	var st := _peek(logic)
	if st.is_empty() or st.frame.is_empty():
		return
	var f: Dictionary = st.frame
	st.frame = {}
	if not is_same(f.u, u) or not u.is_alive():
		return
	if f.give > 0.0:
		st.carry[u] = f.give  # 只留一份，后来的盖前面的
	if support_on() and _is_grouped_role(u, int(f.skill.id), "support", FUNCTION, logic.state) and _free(logic, u, f.skill):
		var tp := floorf(XSkillMastery.actual(u, int(f.skill.id), true) / float(conf().free_tp_every))
		u.tp = minf(u.max_tp(), float(u.tp) + XTianqiFamineAlien.tp_gain(logic, u, tp))


## 现在这一下是不是主动帧里那一招
static func _match(logic, u, skill: Dictionary) -> Dictionary:
	var f: Dictionary = _peek(logic).get("frame", {})
	if f.is_empty() or not is_same(f.u, u) or int(f.depth) != logic._exec_depth or XTianqiLedger.is_recast(logic) or not _is_skill(skill):
		return {}
	return f if XTianqiSkillLevel.root(u, int(skill.id)) == int(f.root) else {}


## XBattleLogic.apply 开头：数这一招打到第几段。打全体的每个敌人各算第一段，其余整次施放只有第一段
static func note_hit(logic, u, skill: Dictionary, t) -> void:
	if not ENABLED or not u is XActor:
		return
	var f := _match(logic, u, skill)
	if f.is_empty():
		return
	if XTianqiAttackLine.is_tail(logic):
		f.first = false
		return
	f.hits[t] = int(f.hits.get(t, 0)) + 1
	f.total += 1
	f.first = f.hits[t] == 1 if int(skill.get("scope", 0)) == 2 else f.total == 1


## XDamage.calculate：等级这一层再乘的倍率（余势、孤敌、破绽先手、熟手取最高一样）。选招预览按「现在放会怎样」估
static func effect_mult(item: Dictionary, a, options: Dictionary) -> float:
	if not ENABLED or not a is XActor or not effects_on() or not _is_skill(item):
		return 1.0
	var logic = options.get("tianqi_logic")
	if logic == null:
		return 1.0
	var f: Dictionary = _peek(logic).get("frame", {})
	if not f.is_empty() or not bool(options.get("preview", false)):  # 预览要明写：连珠弩那类派生追击两样都不带，不是预览
		f = _match(logic, a, item)
		return 1.0 if f.is_empty() else 1.0 + maxf(f.flat, float(conf().opener) if f.opener and f.first else 0.0)
	var p := _plan(logic, a, item)
	var more := maxf(0.0, float(conf().opener) - p.flat) if p.opener else 0.0
	return 1.0 + p.flat + more / maxf(1.0, maxf(1.0, float(item.get("yepEffects", 1)) - XTianqiSkills.gear_if_off(a, item)) * maxi(1, int(item.get("scope", 1)) - 2 if int(item.get("scope", 1)) <= 6 else 1))  # 随机几个目标的（范围 4～6）一轮打 2～4 段


# ---- 持续伤害、持续回复、绵长 ----

## 正在结算的招 [出手者, 招]，一层套一层（XBattleLogic.apply 进出）。命中叠层、随机挂状态这些不带技能的写法靠它认招
static var _applying := []


static func apply_begin(u, skill) -> void:
	_applying.append([u, skill])


static func apply_end() -> void:
	_applying.pop_back()


## 记「这个状态是几级挂的」只有这一处：XBattler._add_state 记施加者的同一行。每次挂上、刷新都走，换了人、换了招就盖掉旧的。
## 认正在结算的招；不在结算里（行动序列挂的）认主动帧那一招；施加者对不上、没有施加者的不算
## 普攻挂的（白晶晶 10720 的骨毒）记这一下普攻等级的倍数 [倍数, 普攻]，只看 XTianqiAttackLine.LEVEL，不用本类的总开关（T881）
static func state_landed(b, id: int, source) -> void:
	if not _marks():
		return
	var logic = XAlienBattle.active_logic()
	if logic == null or not (on(logic.state) or XTianqiAttackLine.level_on()):
		return
	var by := []
	if not _applying.is_empty():
		by = _applying.back()
	else:
		var f: Dictionary = _peek(logic).get("frame", {})
		if not f.is_empty() and int(f.depth) == logic._exec_depth:
			by = [f.u, f.skill]
	var row = null
	if not by.is_empty() and source is XActor and is_same(by[0], source) and _is_skill(by[1]):
		var rate := XTianqiAttackLine.level_rate(by[1], source)
		var n := over(source, int(by[1].id)) if rate < 0.0 and on(logic.state) else 0
		if rate >= 0.0 and rate != 1.0:
			row = [rate, ATTACK_TYPE]
		elif n > 0:
			row = [n, role_of(source, int(by[1].id))]
	put_state(logic, b, id, row)


## 状态是几级挂的：没有＝null。状态搬到别人身上（转移、传染）时和施加者一起带走
static func state_level(logic, b, id: int):
	return ((_peek(logic).get("states", {}) as Dictionary).get(b, {}) as Dictionary).get(id) if _marks() else null


static func put_state(logic, b, id: int, row) -> void:
	if not _marks() or logic == null or (row == null and _peek(logic).is_empty()):
		return
	var states: Dictionary = _store(logic).states
	if not states.has(b):
		states[b] = {}
	if row == null:
		states[b].erase(id)
	else:
		states[b][id] = row


## 绵长：主动帧里 13 级的功能招给名单内的状态多 1 回合（状态挂上、回合数定完之后）
static func extend_state(logic, u, t, id: int, skill) -> void:
	if not ENABLED or not EFFECTS or not u is XActor or not t is XActor or not _is_skill(skill) or not on(logic.state) or not t.state_ids.has(id):
		return
	var sid := int(skill.id)
	if (conf().extend.get(str(sid), []) as Array).has(float(id)) and _own_effect(u, sid) and not _match(logic, u, skill).is_empty():
		t.state_turns[id] = int(t.state_turns.get(id, 0)) + int(conf().extend_turns)


## 行动序列挂的状态没带技能：认当前主动帧
static func extend_seq_state(logic, t, id: int) -> void:
	if not ENABLED:
		return
	var f: Dictionary = _peek(logic).get("frame", {})
	if not f.is_empty() and int(f.depth) == logic._exec_depth:
		extend_state(logic, f.u, t, id, f.skill)


static func _state_row(logic, b, id: int) -> Array:
	return ((_peek(logic).get("states", {}) as Dictionary).get(b, {}) as Dictionary).get(id, [])


## 按施加者能力算的持续伤害：施放时在 10 级以上几级，就多几份 10%；healing＝治疗招挂的、按这条路结算的每回合回血，跟治疗量走
static func dot_mult(logic, b, id: int, healing := false) -> float:
	if not _marks() or logic == null:
		return 1.0
	var r := _state_row(logic, b, id)
	if r.is_empty():
		return 1.0
	if r[1] == ATTACK_TYPE:
		return float(r[0]) if not healing and XTianqiAttackLine.level_on() else 1.0
	if not on(logic.state):
		return 1.0
	if healing:
		return 1.0 + float(conf().heal_per_level) * int(r[0]) if SUPPORT and r[1] == HEAL else 1.0
	return 1.0 + float(conf().damage_per_level) * int(r[0]) if LEVELS and (conf().damage_types as Array).has(r[1]) else 1.0


## 治疗招挂的每回合回血：多出来的那部分比例（XBattleLogic._regenerate 加进再生率）
static func regen_add(logic, b) -> float:
	if not ENABLED or not support_on():
		return 0.0
	var out := 0.0
	var rows: Dictionary = (_peek(logic).get("states", {}) as Dictionary).get(b, {})
	for id in rows:
		if rows[id][1] != HEAL or not b.state_ids.has(id):
			continue
		for tr in XDB.rec("States", id).get("traits", []):
			if int(tr.code) == XBattler.TRAIT_XPARAM and int(tr.dataId) == 7 and float(tr.value) > 0.0:
				out += float(tr.value) * float(conf().heal_per_level) * int(rows[id][0])
	return out


# ---- 治疗、复活、盈护 ----

static func heal_mult(a, item: Dictionary) -> float:
	if not ENABLED or not support_on() or not a is XActor or not _is_skill(item) or not _is_grouped_role(a, int(item.id), "heal", HEAL):
		return 1.0
	return 1.0 + float(conf().heal_per_level) * over(a, int(item.id))


## 复活后的生命多几成（生命上限的比例）
static func revive_add(a, item: Dictionary) -> float:
	if not ENABLED or not support_on() or not a is XActor or not _is_skill(item) or not _is_grouped_role(a, int(item.id), "revive", REVIVE):
		return 0.0
	return float(conf().revive_per_level) * over(a, int(item.id))


## 盈护：这一下治疗溢出的部分变护盾，补到生命上限的 8% 为止。shield0＝回春结算之前的护盾：两样都有时按高的那个上限算，不相加
static func overheal(logic, u, skill: Dictionary, t, r: Dictionary, hp_before: float, shield0: float) -> void:
	if not ENABLED or not effects_on() or not u is XActor or not t is XActor or not t.is_alive() or float(r.get("hp", 0.0)) >= 0.0:
		return
	if _match(logic, u, skill).is_empty() or not _is_grouped_role(u, int(skill.id), "heal", HEAL, logic.state) or not _own_effect(u, int(skill.id)):
		return
	var cap := floorf(t.mhp * float(conf().overheal_shield))
	var over_heal := -float(r.hp) - maxf(0.0, t.hp - hp_before)
	var add := floorf(minf(over_heal, cap - shield0) - (t.shield - shield0))
	if add > 0.0:
		var now: float = t.shield
		t.add_shield(add)
		if t.shield > now:
			t.shield = maxf(now, minf(t.shield, cap))  # 护盾加成也不许冲过 8%


# ---- 护盾招（T887） ----

## 名单在 skill_peak.json 的 shield.ids：turns＝计回合的盾，13 级多持续几回合；amount＝不计回合的盾，13 级盾量再加一成
static func shield_kind(a, skill_id: int) -> String:
	return str(conf().shield.ids.get(str(skill_id), "")) if _is_grouped_role(a, skill_id, "support", FUNCTION) else ""


## 给出的盾量乘多少：11 级起每级 +5%，不计回合的盾 13 级再 +10%。每招原来的盾量上限在乘完之后照旧封
static func shield_mult(a, skill_id: int) -> float:
	if not ENABLED or not a is XActor or not on() or shield_kind(a, skill_id) == "":
		return 1.0
	var out := 1.0 + (float(conf().shield.per_level) * over(a, skill_id) if SUPPORT else 0.0)
	return out + (float(conf().shield.top) if EFFECTS and shield_kind(a, skill_id) == "amount" and _own_effect(a, skill_id) else 0.0)


## 计回合的盾 13 级多持续几回合
static func shield_turns(a, skill_id: int) -> int:
	return int(conf().shield.turns) if ENABLED and a is XActor and effects_on() and shield_kind(a, skill_id) == "turns" and _own_effect(a, skill_id) else 0


# ---- 消耗、冷却 ----

## XBattleLogic._skill_cost（各角色模块改完消耗之后）
static func cost(a, skill: Dictionary, c: Dictionary) -> Dictionary:
	var rate := cost_rate(a, skill)
	return c if rate == 1.0 else {"mp": _cut(int(c.mp), rate), "tp": _cut(int(c.tp), rate)}


static func hp_cost(a, skill: Dictionary, v: int) -> int:
	var rate := cost_rate(a, skill)
	return v if rate == 1.0 else _cut(v, rate)


static func _cut(v: int, rate: float) -> int:
	return maxi(1, floori(v * rate + 0.000001)) if v > 0 else v


static func cost_rate(a, skill: Dictionary) -> float:
	if not ENABLED or not support_on() or not a is XActor or not _is_skill(skill):
		return 1.0
	var id := int(skill.id)
	var type := XTianqiSkillLevel.type_of(a, id)
	var is_sup_cat := type in [HEAL, REVIVE, FUNCTION]
	if not is_sup_cat and XTianqiSkillCategory.on():
		is_sup_cat = XTianqiSkillCategory.role_of(a, id) in ["heal", "revive", "support"]
	if not is_sup_cat:
		return 1.0
	var top := int(conf().train_max)
	var lv := XSkillMastery.actual(a, id, true)
	var cut := float(conf().cost_per_level) * mini(lv, top)
	if _is_grouped_role(a, id, "support", FUNCTION):
		var n := clampi(lv - top, 0, int(conf().max_level) - top)
		if n == int(conf().max_level) - top and (conf().extend.has(str(id)) or conf().cooldown.has(str(id)) or conf().shield.ids.has(str(id))):
			n -= 1  # 13 级拿了绵长、冷却或护盾的，不再多省这一档
		cut += float(conf().function_cost_step) * n
	return 1.0 - cut


## 功能招 13 级比 12 级多省的那一档（界面用，不看现在几级）；拿了绵长、冷却的和没有消耗的是 0。规则同上面 cost_rate
static func top_saving(a, skill: Dictionary) -> float:
	if not ENABLED or not support_on() or not a is XActor or skill.is_empty() or not _is_grouped_role(a, int(skill.id), "support", FUNCTION):
		return 0.0
	if conf().extend.has(str(int(skill.id))) or conf().cooldown.has(str(int(skill.id))) or conf().shield.ids.has(str(int(skill.id))):
		return 0.0
	var nc := XBattleLogic.note_costs(skill)
	var paid := skill.has("mpCostCurrentRate") or (not nc.has("mpCost") and int(skill.get("mpCost", 0)) > 0) or (not nc.has("tpCost") and int(skill.get("tpCost", 0)) > 0) \
		or ["mpCost", "mpCostPer", "tpCost", "tpCostPer", "hpCost", "hpCostPer"].any(func(k): return float(nc.get(k, 0.0)) > 0.0)
	return float(conf().function_cost_step) if paid else 0.0


## 没有消耗的功能招；放完不占行动的不算（不然能一直切着回 TP）
static func _free(logic, u, skill: Dictionary) -> bool:
	if bool(XTianqiSkills.spec(int(skill.id)).get("free_action", false)) or skill.has("mpCostCurrentRate"):
		return false
	var nc := XBattleLogic.note_costs(skill)
	if ["mpCost", "mpCostPer", "tpCost", "tpCostPer", "hpCost", "hpCostPer"].any(func(k): return float(nc.get(k, 0.0)) > 0.0):
		return false
	if (not nc.has("mpCost") and int(skill.get("mpCost", 0)) > 0) or (not nc.has("tpCost") and int(skill.get("tpCost", 0)) > 0):
		return false
	var c: Dictionary = XTianqiTrumpet.famine_raw(func(): return logic.skill_cost(u, skill, true))  # 按招本来的消耗判：号卷六号第 1 回合全免不算没有消耗（T884 复核 P3-1）
	return int(c.mp) <= 0 and int(c.tp) <= 0


static func cooldown(a, skill_id: int, turns: float) -> float:
	if not ENABLED or not effects_on() or not a is XActor or not conf().cooldown.has(str(skill_id)) or not _own_effect(a, skill_id):
		return turns
	return maxf(1.0, turns - float(conf().cooldown[str(skill_id)]))


## 五条悟·茈：13 级多算一对，不超过原来的最高对数
static func pairs(a, skill_id: int, n: int, top: int) -> int:
	if not ENABLED or n < 1 or not effects_on() or not a is XActor or not conf().pairs.has(str(skill_id)) or not _own_effect(a, skill_id):
		return n
	return maxi(n, mini(top, n + int(conf().pairs[str(skill_id)])))
