class_name XTianqiAffixBattle
extends RefCounted
## 【cc·未经审查】天启篇词条的战斗结算（天启篇词条重构设计稿 v0.3 第 3.7、4～7、8.4 节；数值一律读 XTianqiAffixTable 的 affix_table.json）。
##
## 生效条件：ENABLED（O-335）且是天启篇存档，发行构建另要 XTianqi.RELEASE_OPEN（同七印装备）。原版档、关着时一条都不跑。
## 认装备：装备实例上的
##   tianqi_affixes：[{key, tier, grade, extra}…]（通用装备掷词条接线后用这个键，tier 1～4）；
##   qiyin.affixes：[{key, grade, extra}…]（七印祭坛装备，一律四阶）。
## 叠法（表里 stack）：sum 同名相加；multiply 每条相乘（叠不到 0）；max_per_actor 一人同名只取最高；max_party 全队（上场＋助力位）同名只取最高。
## 记进哪里（表里 pool）：
##   stat → XActor.param_rate（×(1＋合计%)）；xparam／regen → XActor.xparam（加百分点）；
##   final_damage（伤害加成、先声、背水、猎首）→ 伤害帧 finalAdd（和别的伤害加成同一个加法池）；crit_multiplier → criticalAdd；
##   skill_damage → skillMultiplier（只算非普攻）；element_damage → elementAdd[系]；damage_taken → incomingMultiplier（每条相乘）；
##   target_vulnerability（破绽）→ 目标 incomingMultiplier；target_debuff（压制）→ XEnemy.xparam；heal_* → healingMultiplier；
##   lifesteal、on_kill、heal_overflow → 每次 apply 之后；battle_start → 开战；target_rate → XActor.sparam(0)；skill_cost → 技能消耗；
##   state_rate → 有害状态的附加几率；recast → 行动结束；attack_times → XActor.attack_times_add；extra_action → XActor.action_plus_set；
##   drop_rate、exp_gold → 奖励（全队相加，助力位也算）。
## 接法（各一行）：battle_logic 的 start／begin_action／after_apply／end_action／end_turn／finish、_skill_cost、state_rate、drop_chances、rewards、
## _calculate_damage（记这一击暴击没有，给「坚韧」）；actor.gd 的 param_rate／xparam／sparam／attack_times_add／action_plus_set；
## enemy.gd 的 xparam；actor_damage_hooks 的 capture。

## 开关（O-335）：false＝天启篇词条在战斗里没有任何效果（只显示在装备说明里）
static var ENABLED := true
## O-625（T293 战斗提速）：damage_ops 先看有没有「技能伤害」词条，有才问 is_attack（一次约 70～100 µs）；结果不变。false＝回退（先问 is_attack）
static var LAZY_ATTACK := true

## 开关（O-611，T232）：true＝「斩获」在动作序列招（含普攻）上也认击倒：挂 IMMORTAL 被打到 0 血的目标先记待定，
## end_action（序列已收尾、该倒的已倒）再按 is_dead() 认、回血回魔；false＝回退：只认 after_apply 当场 is_dead() 的（序列招上认不到）。
## 和七印的 XTianqiQiyinEffects.SEQ_KILLS 同一办法，分开关
static var SEQ_KILLS := true
## T530（v0.16 六.4 / 九.7甲·8）：随机词条减伤 −25%、单系抗 −40%、回复 15%、再释 20% 先封再并套，
## 回复套只算一套（5%），守套减伤（单 −15%、两 −19%）不折，吸血单次施放 20%，随机词条进攻面例外不封。false＝回退旧行为
static var CAPS_V16 := true
## T530（v0.16 九.19 甲）：随机词条元素抗性退出 incomingMultiplier，改由 damage.gd 并入各自属性候选（双系取伤害大的）。false＝回退旧行为
static var RESIST_PER_ELEMENT := true

const PARAM_KEYS := ["mhp", "mmp", "atk", "def", "mat", "mdf", "agi", "luk"]
const XPARAM_INDEX := {"hit": 0, "eva": 1, "cri": 2, "hrg": 7, "mrg": 8}
const DEFAULT_TIER := 4
const DEATH_STATE := 1

## 这一击是不是暴击（battle_logic._calculate_damage 记、算完清；伤害钩子里拿不到 options）
static var crit_now := false


static func on(s = null) -> bool:
	if not ENABLED:
		return false
	if s == null:
		s = XState.current
	return XTianqi.active(s) and (XTianqi.RELEASE_OPEN or not ReleaseEntry.is_release())


# ---- 认装备、汇总 ----

## 装备实例上的天启篇词条 [{key, tier, grade, extra}…]
static func item_affixes(e) -> Array:
	var out := []
	if not (e is Dictionary):
		return out
	var list = e.get("tianqi_affixes", null)
	if list is Array:
		for x in list:
			if x is Dictionary:
				out.append(x)
	var m = e.get("qiyin", null)
	if m is Dictionary and m.get("affixes", null) is Array:
		for x in m.affixes:
			if x is Dictionary:
				var d: Dictionary = x.duplicate()
				d.tier = int(x.get("tier", DEFAULT_TIER))
				out.append(d)
	return out


static func _equips(a) -> Array:
	return (a as XActor).equip_list() if a is XActor else []


## 词条的汇总键：随机系、变体各自分开（元素增伤:fire、引敌／避敌:draw）
static func _key_of(x: Dictionary) -> String:
	var k := str(x.get("key", ""))
	var extra = x.get("extra", {})
	if extra is Dictionary:
		if extra.has("element"):
			k += ":" + str(extra.element)
		if extra.has("variant"):
			k += ":" + str(extra.variant)
	return k


## 按叠法把一串词条折成 {汇总键: 数值}。multiply 存的是乘数（两条 5% → 0.9025），其余存百分数。
## 光环带第二个数（暴怒的爆伤）另存 "<键>#2"。
static func fold(entries: Array) -> Dictionary:
	var p := {}
	for x in entries:
		var key := str(x.get("key", ""))
		var a := XTianqiAffixTable.affix(key)
		if a.is_empty():
			continue
		var tier := int(x.get("tier", DEFAULT_TIER))
		var grade := str(x.get("grade", "normal"))
		var v = x.value if x.has("value") else XTianqiAffixTable.value(key, tier, grade)  # 直接给数的（原版套装模板，T515）不按成色取
		if v == null:
			continue
		var k := _key_of(x)
		match str(a.get("stack", "sum")):
			"multiply":
				p[k] = float(p.get(k, 1.0)) * maxf(0.0, 1.0 - float(v) / 100.0)
			"max_per_actor", "max_party":
				p[k] = maxf(float(p.get(k, 0.0)), float(v))
			_:
				p[k] = float(p.get(k, 0.0)) + float(v)
		var sv = XTianqiAffixTable.secondary_value(key, tier, grade)
		if sv != null:
			p[k + "#2"] = maxf(float(p.get(k + "#2", 0.0)), float(sv))
	return p


## 合并单条已折算词条进汇总字典 p
static func _merge_entry(p: Dictionary, key: String, k: String, v: float) -> void:
	var a := XTianqiAffixTable.affix(key)
	match str(a.get("stack", "sum")):
		"multiply":
			p[k] = float(p.get(k, 1.0)) * maxf(0.0, 1.0 - v / 100.0)
		"max_per_actor", "max_party":
			p[k] = maxf(float(p.get(k, 0.0)), v)
		_:
			p[k] = float(p.get(k, 0.0)) + v


## 一人身上的词条拆分汇总（不含光环）：{p, affix_hrg, suit_hrg}
## T530（CAPS_V16）：先对随机词条本身封顶（减伤 −25%、单系抗 −40%、回复 15%、再释 20%；进攻面例外不封），
## 再并入模板套（回复套只算一套 5%，守套 −15%／两套 −19% 完整乘在后面、不折）。
static func personal_parts(a) -> Dictionary:
	var affix_list := []
	for e in _equips(a):
		for x in item_affixes(e):
			if str(XTianqiAffixTable.affix(str(x.get("key", ""))).get("layer", "")) != "aura":
				affix_list.append(x)
	var suit_list := XTianqiSuits.affix_entries(a)  # 天启篇原版套装模板的效果（T515）
	if not CAPS_V16 or not XTianqi.active(XState.current):
		var all := affix_list.duplicate()
		all.append_array(suit_list)
		var p_old := fold(all)
		return {"p": p_old, "affix_hrg": float(fold(affix_list).get("hrg", 0.0)), "suit_hrg": float(fold(suit_list).get("hrg", 0.0))}
	var p := fold(affix_list)
	var dr_cap := XTianqiLedger.split_cap_affix("damage_reduction_pct", 25.0)
	var er_cap := XTianqiLedger.split_cap_affix("element_resist_pct", 40.0)
	var hrg_cap := XTianqiLedger.split_cap_affix("hrg_pct", 15.0)
	var rc_cap := XTianqiLedger.split_cap_affix("recast_pct", 20.0)
	var gear_dr := XTianqiAbyssWeapons.damage_taken_rate(a)  # T931：铁卫长戟「所受伤害 −5%」，和词条减伤一起封顶
	if gear_dr != 1.0:
		p["damage_reduction"] = float(p.get("damage_reduction", 1.0)) * gear_dr
	if p.has("damage_reduction"):
		p["damage_reduction"] = maxf(1.0 - dr_cap / 100.0, float(p["damage_reduction"]))
	for k in p.keys():
		if str(k).begins_with("element_resist:"):
			p[k] = maxf(1.0 - er_cap / 100.0, float(p[k]))
	if p.has("hrg"):
		p["hrg"] = minf(hrg_cap, float(p["hrg"]))
	for rk in ["recast:zhan", "recast:mo"]:
		if p.has(rk) and not XTianqiLedger.uncap_actions_on():
			p[rk] = minf(rc_cap, float(p[rk]))
	var affix_hrg := float(p.get("hrg", 0.0))
	# 并入模板套：回复套全身只算一套（取高、上限 5%）；守套减伤单独累乘封两套 −19% 后再乘到词条减伤上（单套 −15% 不折）
	var suit_hrg := 0.0
	var suit_dr := 1.0
	var suit_hrg_cap := XTianqiLedger.split_cap_line("suit", "hrg_pct", 0.05) * 100.0
	var suit_dr_two_cap := XTianqiLedger.split_cap_line("suit", "def_reduce_two_pct", 0.19) * 100.0
	for x in suit_list:
		var key := str(x.get("key", ""))
		var adef := XTianqiAffixTable.affix(key)
		if adef.is_empty():
			continue
		var v = x.value if x.has("value") else XTianqiAffixTable.value(key, int(x.get("tier", DEFAULT_TIER)), str(x.get("grade", "normal")))
		if v == null:
			continue
		var fv := float(v)
		if key == "hrg":
			suit_hrg = minf(suit_hrg_cap, maxf(suit_hrg, fv))
		elif key == "damage_reduction":
			suit_dr *= maxf(0.0, 1.0 - fv / 100.0)
		else:
			_merge_entry(p, key, _key_of(x), fv)
	if suit_hrg > 0.0:
		p["hrg"] = float(p.get("hrg", 0.0)) + suit_hrg
	if suit_dr < 1.0:
		suit_dr = maxf(1.0 - suit_dr_two_cap / 100.0, suit_dr)
		p["damage_reduction"] = float(p.get("damage_reduction", 1.0)) * suit_dr
	return {"p": p, "affix_hrg": affix_hrg, "suit_hrg": suit_hrg}


## 一人身上的词条（不含光环）
static func personal(a) -> Dictionary:
	return personal_parts(a).p


## 一人身上的光环
static func auras_of(a) -> Dictionary:
	var list := []
	for e in _equips(a):
		for x in item_affixes(e):
			if str(XTianqiAffixTable.affix(str(x.get("key", ""))).get("layer", "")) == "aura":
				list.append(x)
	return fold(list)


## 吃光环、算全队掉落阅历的人：出战栏上场格＋助力位（只取已建好的角色，不在这里新建）
static func members(s = null) -> Array:
	if s == null:
		s = XState.current
	var out := []
	if s == null:
		return out
	for i in range(mini(XTianqi.HELPER_SLOT + 1, s.battle_slots.size())):
		var id := int(s.battle_slots[i])
		if id > 0 and s.party.has(id) and s.actors.has(id):
			out.append(s.actors[id])
	return out


## 全队光环：同名取最高
static func party_aura(list: Array) -> Dictionary:
	var out := {}
	for m in list:
		var p := auras_of(m)
		for k in p:
			out[k] = maxf(float(out.get(k, 0.0)), float(p[k]))
	return out


## 全队相加的词条（物品掉落、阅历；助力位也算）
static func party_sum(list: Array, key: String) -> float:
	var n := 0.0
	for m in list:
		n += float(personal(m).get(key, 0.0))
	return n


## 由词条汇总算出的属性：{param: [8 个 %], xparam: {下标: 百分点}, crit_add: %}
static func derive(p: Dictionary, aura: Dictionary) -> Dictionary:
	var param := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var xp := {}
	var crit_add := 0.0
	for src in [p, aura]:
		for k in src:
			var ks := str(k)
			if ks.ends_with("#2"):
				if str(XTianqiAffixTable.affix(ks.trim_suffix("#2")).get("secondary", {}).get("pool", "")) == "crit_multiplier":
					crit_add += float(src[k])
				continue
			var a := XTianqiAffixTable.affix(ks.get_slice(":", 0))
			var pool := str(a.get("pool", ""))
			if not pool in ["stat", "xparam", "regen", "crit_multiplier"]:
				continue
			if pool == "crit_multiplier":
				crit_add += float(src[k])
				continue
			var stats: Array = a.get("stats", [a.get("stat", "")])
			for st in stats:
				if pool == "stat":
					var i := PARAM_KEYS.find(str(st))
					if i >= 0:
						param[i] += float(src[k])
				elif XPARAM_INDEX.has(str(st)):
					var j := int(XPARAM_INDEX[str(st)])
					xp[j] = float(xp.get(j, 0.0)) + float(src[k])
	return {"param": param, "xparam": xp, "crit_add": crit_add}


# ---- 本场数据 ----

static func _store(logic) -> Dictionary:
	if logic == null or not logic.has_meta("xaffix"):
		return {}
	return logic.get_meta("xaffix")


static func _active(logic) -> bool:
	return logic != null and logic.has_meta("xaffix")


static func _logic():
	return XAlienBattle.active_logic()


## 一人的词条视图 {p, aura, d, member, affix_hrg, suit_hrg}：战斗中按开战时缓存，战斗外现算
static func view(a) -> Dictionary:
	if not (a is XActor):
		return {}
	var st := _store(_logic())
	if not st.is_empty():
		if not st.views.has(a) or not _same_equips(st.views[a].eq, (a as XActor).equips):
			var member: bool = st.members.has(a)
			var parts := personal_parts(a)
			var p: Dictionary = parts.p
			var aura: Dictionary = st.aura if member else {}
			st.views[a] = {"p": p, "aura": aura, "d": derive(p, aura), "member": member,
				"affix_hrg": float(parts.affix_hrg), "suit_hrg": float(parts.suit_hrg),
				"eq": (a as XActor).equips.duplicate()}
		return st.views[a]
	if not on():
		return {}
	var ms := members()
	var member := ms.has(a)
	var parts := personal_parts(a)
	var p: Dictionary = parts.p
	var aura: Dictionary = party_aura(ms) if member else {}
	return {"p": p, "aura": aura, "d": derive(p, aura), "member": member,
		"affix_hrg": float(parts.affix_hrg), "suit_hrg": float(parts.suit_hrg)}


## 战斗中换了装备（同一格换了实例）就重算这个人的视图（光环按开战时的全队算）
static func _same_equips(x: Array, y: Array) -> bool:
	if x.size() != y.size():
		return false
	for i in x.size():
		if not is_same(x[i], y[i]):
			return false
	return true


## 技能等级词条（XTianqiSkillAffix）：战斗中按开战时的视图缓存，战斗外现算
static func skill_levels(a) -> Dictionary:
	if _store(_logic()).is_empty():
		return XTianqiSkillAffix.levels(a)
	var v := view(a)
	if not v.has("skill_lv"):
		v["skill_lv"] = XTianqiSkillAffix.levels(a)
	return v.skill_lv


static func _pv(a, key: String) -> float:
	var v := view(a)
	return float(v.get("p", {}).get(key, 0.0)) if not v.is_empty() else 0.0


static func _unit(logic, b) -> Dictionary:
	var st := _store(logic)
	if not st.units.has(b):
		st.units[b] = {"first_turn": -1, "expose": 0.0, "expose_turns": 0, "suppress": 0.0, "suppress_turns": 0}
	return st.units[b]


## 开战（startBattle 之后，开场 TP 已掷）：建本场数据、开场护盾、初始 TP
static func start(logic) -> void:
	XTianqiAlienAffix.start(logic)  # 天启篇新异化词条（临终、再动、节俭、带毒）
	if logic.has_meta("xaffix"):
		logic.remove_meta("xaffix")
	if not on(logic.state):
		return
	var ms: Array = logic.actors.duplicate()
	for m in members(logic.state):
		if not ms.has(m):
			ms.append(m)
	logic.set_meta("xaffix", {"members": ms, "aura": party_aura(ms), "views": {}, "units": {}, "act": {}, "depth": 0})
	for a in logic.actors:
		if not (a is XActor) or not a.is_alive():
			continue
		var sh := _pv(a, "opening_shield")
		if sh > 0.0:
			a.add_shield(floorf(a.mhp * sh / 100.0))
		var tp := _pv(a, "initial_tp")
		if tp > 0.0:
			a.tp = minf(a.max_tp(), a.tp + tp)


static func finish(logic) -> void:
	XTianqiAlienAffix.finish(logic)
	if logic != null and logic.has_meta("xaffix"):
		logic.remove_meta("xaffix")


# ---- 面板（XActor／XEnemy 调） ----

static func param_rate(a, i: int) -> float:
	return _param_rate(a, i) * XTianqiAlienAffix.param_rate(a, i)  # 新异化词条「临终」：攻击、魔攻


static func _param_rate(a, i: int) -> float:
	if not ENABLED or not (a is XActor) or i < 0 or i > 7:
		return 1.0
	var v := view(a)
	if v.is_empty():
		return 1.0
	return maxf(0.0, 1.0 + float(v.d.param[i]) / 100.0)


static func xparam(a, i: int, value: float) -> float:
	if not (a is XActor):
		return value
	if i == 7 and XTianqiLedger.split_caps_on():
		var affix_hrg := 0.0
		var suit_hrg := 0.0
		var aura_hrg := 0.0
		if ENABLED:
			var v := view(a)
			if not v.is_empty():
				affix_hrg = float(v.get("affix_hrg", 0.0))
				suit_hrg = float(v.get("suit_hrg", 0.0))
				aura_hrg = float(v.get("aura", {}).get("aura_recovery", 0.0))
		return XTianqiLedger.cap_actor_hrg(a as XActor, value, affix_hrg, suit_hrg, aura_hrg)
	if not ENABLED:
		return value
	var v := view(a)
	if v.is_empty():
		return value
	return value + float(v.d.xparam.get(i, 0.0)) / 100.0


## 被选为目标的几率（sparam 0）：引敌 ×(1＋%)、避敌 ×(1－%)
static func target_rate(a) -> float:
	if not ENABLED or not (a is XActor):
		return 1.0
	return maxf(0.0, (1.0 + _pv(a, "target_rate:draw") / 100.0) * (1.0 - _pv(a, "target_rate:avoid") / 100.0))


## 连击：攻击次数 +1（一人最多 +1）
static func attack_times(a) -> float:
	if not ENABLED or not (a is XActor):
		return 0.0
	return 1.0 if _pv(a, "combo") > 0.0 else 0.0


## 再动：追加一项行动几率。T826（D463 方案乙）：多件再动词条各自独立掷一次（不再同名取高）；回退关时照旧只取最高一条。
static func action_plus_set(a, rates: Array) -> void:
	XTianqiAlienAffix.action_plus_set(a, rates)  # 新异化词条「再动」
	if not ENABLED or not (a is XActor):
		return
	if XTianqiLedger.uncap_actions_on():
		for e in _equips(a):
			for x in item_affixes(e):
				if str(x.get("key", "")) != "reaction":
					continue
				var tier := int(x.get("tier", DEFAULT_TIER))
				var grade := str(x.get("grade", "normal"))
				var v = x.value if x.has("value") else XTianqiAffixTable.value("reaction", tier, grade)
				if v != null and float(v) > 0.0:
					rates.append(float(v) / 100.0)
		return
	var r := _pv(a, "reaction")
	if r > 0.0:
		rates.append(r / 100.0)


## T285（D237 丙）开关：true＝压制也减敌人暴击闪避（xparam 3）；false＝只减暴击率、闪避率
static var SUPPRESS_CEV := true


## 压制：敌人暴击率、闪避率（SUPPRESS_CEV 开着时连暴击闪避）减百分点（不低于 0）
static func enemy_xparam(e, i: int, value: float) -> float:
	if not ENABLED or not (i == 1 or i == 2 or (SUPPRESS_CEV and i == 3)):
		return value
	var logic = _logic()
	if not _active(logic) or not _store(logic).units.has(e):
		return value
	var u: Dictionary = _store(logic).units[e]
	if int(u.suppress_turns) <= 0:
		return value
	return maxf(0.0, value - float(u.suppress) / 100.0)


# ---- 伤害、治疗（XActorDamageHooks.capture 调；只做加和乘） ----

static func damage_ops(item: Dictionary, a, b) -> Array:
	return _damage_ops(item, a, b) + XTianqiAlienAffix.damage_ops(item, a, b)  # 新异化词条「再动」承伤、「节俭」受到的回复


static func _damage_ops(item: Dictionary, a, b) -> Array:
	var logic = _logic()
	if not _active(logic) or a == null or b == null:
		return []
	var ops := []
	var type := int(item.get("damage", {}).get("type", 0))
	if type == 3:
		for x in [[a, "heal_dealt", "healingMultiplier"], [b, "heal_received", "healingTaken"]]:
			var hm := 1.0 + _pv(x[0], x[1]) / 100.0 if x[0] is XActor else 1.0
			if hm != 1.0:
				ops.append({"op": "mul", "field": x[2], "value": hm})
		return ops
	if not type in [1, 5]:
		return ops
	var st := _store(logic)
	if a is XActor and not (b is XActor):
		var v := view(a)
		var p: Dictionary = v.p
		var fin := float(p.get("final_damage", 0.0))
		var f: Dictionary = st.act
		if not f.is_empty() and is_same(f.u, a) and bool(f.get("first", false)):
			fin += float(p.get("first_strike", 0.0))
		var ls: Dictionary = XTianqiAffixTable.affix("last_stand").get("condition", {})
		if p.has("last_stand") and a.mhp > 0.0 and a.hp < a.mhp * float(ls.get("rate", 30)) / 100.0:
			fin += float(p.last_stand)
		if p.has("headhunter") and _ranked(b):
			fin += float(p.headhunter)
		if fin != 0.0:
			ops.append({"op": "add", "field": "finalAdd", "value": fin / 100.0})
		if float(v.d.crit_add) != 0.0:
			ops.append({"op": "add", "field": "criticalAdd", "value": float(v.d.crit_add) / 100.0})
		if (float(p.get("skill_damage", 0.0)) != 0.0 and XTianqiBreaker.eats_skill_dmg(a, item)) if LAZY_ATTACK else (XTianqiBreaker.eats_skill_dmg(a, item) and float(p.get("skill_damage", 0.0)) != 0.0):
			ops.append({"op": "add", "field": "normalAdd" if XTianqiLedger.pool_on("POOL_AFFIX_SKILL") else "skillMultiplier", "value": float(p.skill_damage) / 100.0})  # 伤害加成总账期二：词条技能伤进①
		for k in p:
			if str(k).begins_with("element_damage:"):
				var eid := element_id(str(k).get_slice(":", 1))
				if eid > 0:
					ops.append({"op": "add", "field": "elementAdd", "element": eid, "value": float(p[k]) / 100.0})
	if b is XActor:
		var m := _taken_mult(logic, item, a, b)
		var actor_expose := XTianqiElements.combined_exposure_pct(logic, b, 0.0)  # T485 B2：首领雷电打我方挂感电（受伤 +11%），同易伤格
		if actor_expose > 0.0:
			m *= 1.0 + actor_expose / 100.0
		if m != 1.0:
			ops.append({"op": "mul", "field": "incomingMultiplier", "value": m})
	else:
		var affix_expose := float(st.units[b].expose) if st.units.has(b) and int(st.units[b].expose_turns) > 0 else 0.0
		var total_expose := XTianqiElements.combined_exposure_pct(logic, b, affix_expose)
		if total_expose > 0.0:
			ops.append({"op": "mul", "field": "incomingMultiplier", "value": 1.0 + total_expose / 100.0})
	return ops


## 打到角色身上的承伤乘数：减伤、磐石、不屈、坚韧（这一击暴击）、庇护光环，每条相乘。
## T530（RESIST_PER_ELEMENT）：随机词条元素抗性退出这里，改由 damage.gd 调 element_resist_mult 并入各自一系候选（双系取伤害大的）。
static func _taken_mult(_logic_ref, item: Dictionary, a, b) -> float:
	var v := view(b)
	if v.is_empty():
		return 1.0
	var p: Dictionary = v.p
	var m := float(p.get("damage_reduction", 1.0))
	if not RESIST_PER_ELEMENT:
		var es: Array = XDamage.action_elements(item, a) if a != null else []
		for k in p:
			if str(k).begins_with("element_resist:") and es.has(element_id(str(k).get_slice(":", 1))):
				m *= float(p[k])
	if p.has("bulwark") and b.mhp > 0.0 and b.hp > b.mhp * float(XTianqiAffixTable.affix("bulwark").get("condition", {}).get("rate", 70)) / 100.0:
		m *= 1.0 - float(p.bulwark) / 100.0
	if p.has("unyielding") and b.mhp > 0.0 and b.hp < b.mhp * float(XTianqiAffixTable.affix("unyielding").get("condition", {}).get("rate", 30)) / 100.0:
		m *= 1.0 - float(p.unyielding) / 100.0
	if p.has("tenacity") and crit_now:
		m *= 1.0 - float(p.tenacity) / 100.0
	if v.aura.has("aura_shelter"):
		m *= 1.0 - float(v.aura.aura_shelter) / 100.0
	return maxf(0.0, m)


## T530（v0.16 九.19 甲）：单系随机词条元素抗性乘数（已在 personal_parts 封顶至最低 0.60＝−40%），由 damage.gd 按候选元素并入
static func element_resist_mult(b, e: int) -> float:
	if not ENABLED or not RESIST_PER_ELEMENT or not (b is XActor) or e <= 0:
		return 1.0
	var v := view(b)
	if v.is_empty():
		return 1.0
	var key := element_key(e)
	if key == "":
		return 1.0
	return maxf(0.0, float(v.p.get("element_resist:" + key, 1.0)))


## 属性号 → 系键（element_id 的反查）
static func element_key(id: int) -> String:
	var els: Array = XTianqiAffixTable.data().get("elements", [])
	if id >= 1 and id <= els.size():
		return str(els[id - 1].get("key", ""))
	return ""


## 猎首的目标：神话（精英）敌人、首领
static func _ranked(b) -> bool:
	return b is XEnemy and (bool(b.elite) or XTianqiCombat.boss_or(b, bool(b.boss_difficulty_boss) or bool(XEnemy.boss_id(int(b.enemy_id)))))


## 系键 → 属性号（表里 elements 的顺序就是数据库属性 1～9）
static func element_id(key: String) -> int:
	var els: Array = XTianqiAffixTable.data().get("elements", [])
	for i in els.size():
		if str(els[i].get("key", "")) == key:
			return i + 1
	return 0


# ---- 行动 ----

static func _is_damage(skill) -> bool:
	return skill is Dictionary and not skill.is_empty() and int(skill.get("damage", {}).get("type", 0)) in [1, 5]


## 行动开始：记先声（本回合第一次造成伤害的行动）、清本次行动的击杀与目标
static func begin_action(logic, u, skill: Dictionary) -> void:
	if not _active(logic):
		return
	var st := _store(logic)
	if int(st.depth) > 0:
		return
	var f := {"u": u, "skill": skill, "first": false, "harvested": false, "targets": [], "before": {}, "stole": {}}
	st.act = f
	st.last = {}  # T240 R1：上一动的斩获记录不带进来
	if not XTianqiQiyinEffects._active(logic):
		XTianqiQiyinEffects.fu_clear(logic)  # 七印没开时窗口由这里清、开
	if u is XActor and _is_damage(skill) and _pv(u, "first_strike") > 0.0:
		var un := _unit(logic, u)
		if int(un.first_turn) != int(logic.turn):
			un.first_turn = int(logic.turn)
			f.first = true


static func reset_recast_plan(logic) -> void:
	if _active(logic) and XTianqiLedger.uncap_actions_on():
		_store(logic).erase("recast_plan")


## 在变招和定目标完成后锁定主施法计划，独立于命中帧，避免被序列内的强制行动覆盖。
static func note_exec(logic, u, skill: Dictionary, hits: int, targets: Array, is_seq: bool, primary := true, extra := []) -> Dictionary:
	if not primary or not _active(logic) or not XTianqiLedger.uncap_actions_on():
		return {}
	var st := _store(logic)
	if int(st.depth) > 0:
		return {}
	var plan := {
		"u": u, "skill": skill, "exec_hits": maxi(1, hits), "exec_targets": targets.duplicate(), "is_seq": is_seq, "extra": extra,
		"toji": XToji.action.duplicate() if XToji.own(u) else {},
		"sukuna": XSukuna.cast.duplicate() if XSukuna.own(u) else {},
		"black_flash": XBlackFlash.cast.duplicate(),
		"main": XTianqiSkills._mains.get(u, {}).get(int(skill.id)),
	}
	st["recast_plan"] = plan
	return plan


## T826 R2：首放打完补记计划——流萤的施招帧、宿傩神灶实际打中的目标、这次行动被敌人反击过没有（D344）
static func note_cast_done(logic, plan: Dictionary) -> void:
	if plan.is_empty():
		return
	if XLiuying._action(plan.u, plan.skill):
		plan["liuying"] = XLiuying._frame.duplicate()
	if XSukuna.own(plan.u) and int(plan.skill.get("id", 0)) == 10232:
		plan["kamado"] = XSukuna.kamado_hits()
	plan["countered"] = XTianqiCombat.was_countered(logic)


## 这次主行动的首放计划（震印「再次释放」用）；没有返回 {}
static func recast_plan(logic, u) -> Dictionary:
	if not _active(logic):
		return {}
	var plan: Dictionary = _store(logic).get("recast_plan", {})
	return plan if not plan.is_empty() and is_same(plan.u, u) else {}


static func before_apply(logic, u, _skill: Dictionary, t) -> void:
	if not _active(logic) or t == null:
		return
	var f: Dictionary = _store(logic).act
	if not f.is_empty() and is_same(f.u, u):
		f.before[t] = t.hp


## 吸血效率（T978，D563）：三个数只在这里。每一段单独算，回血和单段上限都乘同一个效率；
## 普攻每一整套的第一段、技能对每个敌人的第一段按 first，后面的段按 later；全体、多目标的招（普攻、技能都算）再除以 group；
## 回响和定向再放、反击、补射、追击一律按 later。尾击的份额另乘在上限上（XTianqiAttackLine.tail_share，伤害本来就按份额）
const STEAL_EFF := {"first": 100, "later": 25, "group": 3}
const WEAPON_STEAL_SKILLS := [344]  # 名刀饮血换上的普攻；别的自带吸取的招不归这条管


## 主动那一招自己打在目标身上的一段（再放、反击、派生、溅射、强制的都不是）
static func _steal_main(logic, f: Dictionary, u, skill: Dictionary, t) -> bool:
	return not f.is_empty() and is_same(f.u, u) and int(f.skill.get("id", 0)) == int(skill.get("id", 0)) and int(_store(logic).depth) == 0 and not XTianqiLedger.is_recast(logic) \
		and (logic._direct_target == null or is_same(t, logic._direct_target)) and not logic._exec_forcing and XTianqiBreaker.deriving == 0 and XTianqiSkills.counter_depth == 0 \
		and not XTianqiQiyinEffects.in_derived(logic) and not XTianqiWeaponRework.deriving and not XToji.internal and not XLiuying.sub


## 这一下的吸血：{eff 效率（1＝全额）, used 已经用掉的单段上限}。一次 apply 只定一次，几种吸血共用
static func steal_seg(logic, u, skill: Dictionary, t) -> Dictionary:
	if logic._steal_seg.is_empty():
		var attack: bool = u.is_attack(skill)
		var pct: int = STEAL_EFF.later
		var f: Dictionary = _store(logic).act
		if _steal_main(logic, f, u, skill, t):
			var key = logic._seg_set if attack else t
			if not f.stole.has(key):
				f.stole[key] = true
				pct = STEAL_EFF.first
		var eff := pct / 100.0
		if int(skill.get("scope", 1)) in [2, 4, 5, 6]:
			eff /= STEAL_EFF.group
		logic._steal_seg = {"eff": eff, "used": 0.0}
	return logic._steal_seg


## raw＝没打折的吸血量；返回这一下实际回多少，并从共用的单段上限里扣掉
static func _seg_steal(logic, u, skill: Dictionary, t, raw: float) -> float:
	var seg := steal_seg(logic, u, skill, t)
	var cap: float = u.mhp * float(XTianqiAffixTable.affix("lifesteal").get("cap_per_hit_mhp", 10)) / 100.0 * float(seg.eff) * XTianqiAttackLine.tail_share(logic)
	var heal := floorf(minf(raw * float(seg.eff), maxf(0.0, cap - float(seg.used))))
	seg.used = float(seg.used) + heal
	return heal


## XBattleLogic._life_steal 回血之前
static func weapon_steal(logic, u, skill: Dictionary, heal: float, t) -> float:
	if heal <= 0.0 or not _active(logic) or not (u is XActor) or not int(skill.get("id", 0)) in WEAPON_STEAL_SKILLS:
		return heal
	return _seg_steal(logic, u, skill, t, heal)


## 身上某条词条合计多少（带变体的写 "recast:zhan"）
static func affix_pct(a, key: String) -> float:
	return _pv(a, key)


## 每次 apply 之后：吸血、斩获、破绽、压制、回春
static func after_apply(logic, u, skill: Dictionary, t, r: Dictionary) -> void:
	if not XTianqiAttackLine.is_tail(logic):
		XTianqiAlienAffix.after_apply(logic, u, skill, t, r)  # 新异化词条「带毒」
	if not _active(logic) or not (u is XActor) or t == null:
		return
	var st := _store(logic)
	var f: Dictionary = st.act
	var mine := not f.is_empty() and is_same(f.u, u)
	if mine and not f.targets.has(t):
		f.targets.append(t)
	var hit := not bool(r.get("missed", false)) and not bool(r.get("evaded", false))
	var dmg := float(r.get("hp", 0.0))
	var p: Dictionary = view(u).get("p", {})
	if p.is_empty():
		return
	if hit and dmg > 0.0 and not (t is XActor):
		var ls := float(p.get("lifesteal", 0.0))
		if ls > 0.0 and u.is_alive():
			var heal := _seg_steal(logic, u, skill, t, dmg * XTianqiNoX6.steal_mult(u, t) * ls / 100.0)  # 去全队 ×6：按 ×6 前的伤害算（O-470）
			logic._steal_seg = {}  # 这一下的吸血到此算完
			heal = XTianqiCombat.heal_amount(u, heal, "drain", logic.state)
			if heal > 0.0:
				u.hp = minf(u.mhp, u.hp + heal)
		var tail := XTianqiAttackLine.is_tail(logic)
		if p.has("expose") and not tail:
			var tu := _unit(logic, t)
			tu.expose = maxf(float(tu.expose) if int(tu.expose_turns) > 0 else 0.0, float(p.expose))
			tu.expose_turns = int(XTianqiAffixTable.affix("expose").get("turns", 2))
		if p.has("suppress") and not tail:
			var tu := _unit(logic, t)
			tu.suppress = maxf(float(tu.suppress) if int(tu.suppress_turns) > 0 else 0.0, float(p.suppress))
			tu.suppress_turns = int(XTianqiAffixTable.affix("suppress").get("turns", 2))
			t.param_mark_dirty()
		if p.has("harvest") and mine and not XTianqiLedger.is_recast(logic) and not bool(f.harvested) and t.is_dead() and float(f.before.get(t, 0.0)) > 0.0 and u.is_alive():
			f.harvested = true
			u.hp = minf(u.mhp, u.hp + XTianqiCombat.heal_amount(u, floorf(u.mhp * float(p.harvest) / 100.0), "kill", logic.state))
			u.mp = minf(u.mmp, u.mp + floorf(u.mmp * float(p.harvest) / 100.0))
		elif SEQ_KILLS and p.has("harvest") and mine and not XTianqiLedger.is_recast(logic) and not bool(f.harvested) and t.immortal and t.hp <= 0.0 and float(f.before.get(t, 0.0)) > 0.0:
			var pend: Array = f.get("pending", [])
			if not pend.has(t):
				pend.append(t)
			f.pending = pend  # T232：序列 IMMORTAL 下打到 0 血，end_action 再认
	if dmg < 0.0 and t is XActor and p.has("rejuvenate") and mine and f.before.has(t):
		var overflow := -dmg - maxf(0.0, t.hp - float(f.before[t]))
		var cap := floorf(t.mhp * float(p.rejuvenate) / 100.0)
		var add := minf(overflow, maxf(0.0, cap - t.shield))
		if add > 0.0:
			t.add_shield(floorf(add))


## T530 R2（P1-2）：主行动／词条再释放之外那次施放的吸血计额键（技能追加用 XTianqiSkills 的追加窗口层数区分）
static func _extra_cast_key(logic, u, skill: Dictionary) -> String:
	var acted = logic.get("_acted")
	var n := int(acted.get(u, 0)) if acted is Dictionary else 0
	var fdepth := int(logic.get_meta("xtqs").get("depth", 0)) if logic.has_meta("xtqs") else 0
	return "%d|%d|%d|%d|%d" % [u.get_instance_id(), int(logic.turn), n, int(skill.get("id", 0)), fdepth]


## T826（D463）：这招能不能触发再释放——大招可触发；普攻、物品、防御、每场一次、变身、召唤类除外；数据行写了 no_recast 的招也除外（申公豹三招）
static func can_recast_skill(logic, u, skill) -> bool:
	if not (u is XActor) or not (skill is Dictionary) or skill.is_empty():
		return false
	if u.is_attack(skill) or XBattleLogic.is_item(skill) or skill.has("tianqi_horseman"):
		return false
	var id := int(skill.get("id", 0))
	if id <= 0 or id == XBattleLogic.GUARD_SKILL:
		return false
	var sp := XTianqiSkills.spec(id)
	if bool(sp.get("no_recast", false)) or bool(sp.get("once_per_battle", false)) or bool(sp.get("free_action", false)) or int(sp.get("cooldown", 0)) >= 99:
		return false
	var hdr = sp.get("header", {})
	if hdr is Dictionary and str(hdr.get("冷却时间", "")).contains("每场"):
		return false
	var meta: Dictionary = skill.get("meta", {}) if skill.get("meta") is Dictionary else {}
	var cd_raw = meta.get("Cooldown")
	if cd_raw != null and int(str(cd_raw).strip_edges()) >= 99:
		return false
	var note := str(skill.get("note", ""))
	if note.contains("<OncePerBattle>") or note.contains("<once_per_battle>"):
		return false
	var desc_parts := [str(skill.get("name", "")), str(skill.get("description", ""))]
	var sp_desc = sp.get("desc", [])
	if sp_desc is Array:
		for line in sp_desc:
			desc_parts.append(str(line))
	var full_text := "\n".join(PackedStringArray(desc_parts))
	if full_text.contains("每场一次") or full_text.contains("每场限"):
		return false
	var dmg_type := int(skill.get("damage", {}).get("type", 0))
	if dmg_type == 0:  # 只看不带伤害的招；带伤害又变身的只有「解放·黑龙」，每场一次，上面拦了
		for kw in ["变身", "召唤", "Summon", "领域", "形态", "真身", "觉醒", "解放", "切换"]:
			if full_text.contains(kw):
				return false
	return true


## T826：解析再释放时的有效目标列表（按首放计划，单体目标阵亡时自动改指存活目标）
static func _recast_targets(logic, u, skill: Dictionary, orig_targets: Array, f := {}) -> Array:
	var scope := int(skill.get("scope", 1))
	if scope == 11:
		return [u] if u.is_alive() else []
	if scope in [9, 10]:
		return orig_targets.duplicate()
	if f.has("kamado"):  # T826 R2：神灶只打首放打中的；打空了、打中的都倒了就不再放，也不改指别人
		return orig_targets.filter(func(t): return t != null and t.is_alive()) if (f.kamado as Dictionary).keys().any(func(t): return t.is_alive()) else []
	var alive_foes: Array = logic.alive(logic.enemies)
	var alive_allies: Array = logic.alive(logic.actors)
	var out := []
	var redirected := {}
	for t in orig_targets:
		if t == null:
			continue
		if t.is_alive():
			out.append(t)
		elif redirected.has(t):
			out.append(redirected[t])
		elif scope in [1, 3, 4, 5, 6] and not alive_foes.is_empty():
			var idx: int = int(logic._int(0, alive_foes.size() - 1, "recast_retarget")) if alive_foes.size() > 1 else 0
			redirected[t] = alive_foes[idx]
			out.append(redirected[t])
		elif scope == 7 and not alive_allies.is_empty():
			var idx2: int = int(logic._int(0, alive_allies.size() - 1, "recast_retarget")) if alive_allies.size() > 1 else 0
			redirected[t] = alive_allies[idx2]
			out.append(redirected[t])
	return out


## T1032：普攻后追加一击打谁——这次行动的主目标；倒了随机换一个活着的敌人。主目标是自己人（普攻换成给自己、队友放的招，混乱打到队友）返回 null
static func _follow_target(logic, cast: Dictionary):
	var main = cast.get("main")
	if main == null:
		var tgts: Array = cast.get("exec_targets", cast.get("targets", []))
		main = tgts[0] if not tgts.is_empty() else null
	if main == null or main.is_actor():
		return null
	var foes: Array = logic.alive(logic.enemies)
	if foes.is_empty() or foes.has(main):
		return null if foes.is_empty() else main
	return foes[int(logic._int(0, foes.size() - 1, "tq_gear_follow_target")) if foes.size() > 1 else 0]


## T826（D463）／R1：完整重放整招（含段数、行动序列、反射、掩护与角色施招包装），
## 走实际施招路径 logic._invoke，不耗蓝／TP、不动冷却、层数类不二次扣层；
## 区间内 XTianqiLedger.is_recast(logic) 为真，禁止触发再动、再释放、冷却推进、九曲回针计次与击杀追加效果。
static func replay_skill(logic, u, skill: Dictionary, f: Dictionary) -> Array:
	var logs := []
	var orig: Array = f.get("exec_targets", [])
	if orig.is_empty():
		orig = f.get("targets", [])
	var tgts := _recast_targets(logic, u, skill, orig, f)
	if tgts.is_empty() or not u.is_alive():
		return logs
	var is_seq := bool(f.get("is_seq", false)) and XActionSequence.has_sequence(skill)
	var hits := maxi(1, int(f.get("exec_hits", maxi(1, int(skill.get("repeats", 1))))))
	var saved_toji := XToji.action
	var saved_sukuna := XSukuna.cast
	var saved_flash := XBlackFlash.cast
	var saved_liuying := XLiuying._frame
	XToji.action = f.get("toji", {}).duplicate()
	XSukuna.cast = f.get("sukuna", {}).duplicate()
	if f.has("kamado"):
		XSukuna.cast["kamado_left"] = (f.kamado as Dictionary).duplicate()
	XBlackFlash.cast = f.get("black_flash", {}).duplicate()
	if not XBlackFlash.cast.is_empty():
		XBlackFlash.cast.eligible = false  # 保留觉醒伤害与段数，不掷新黑闪
	XLiuying._frame = f.get("liuying", {}).duplicate()
	XTianqiSkills.set_main(logic, u, skill, f.get("main"), tgts)
	XTianqiLedger.push_recast(logic)
	XTianqiCombat.begin_recast(logic, u, bool(f.get("countered", false)))  # D344：再放和首放合起来最多被反击 1 次
	var extra: Array = f.get("extra", [])
	logs.append({"type": "action", "user": u, "skill": skill, "views": logic.views(), "recast": true})
	if is_seq:
		logic.cast_sequence(u, skill, tgts, logs, true, false, extra, hits)  # 再放不运行序列内的公共事件检查点
	else:
		logic.cast_segments(u, skill, tgts, hits, logs, extra)
	f["countered"] = XTianqiCombat.was_countered(logic)
	XTianqiCombat.end_action(logic)
	XTianqiLedger.pop_recast(logic)
	XLiuying._frame = saved_liuying
	XBlackFlash.cast = saved_flash
	XSukuna.cast = saved_sukuna
	XToji.action = saved_toji
	return logs


## 行动结束：战技回响、魔法回响（T978，XTianqiEcho）。按这一招归哪种，把对口的来源（词条＋角色被动、装备）概率相加，
## 一次出手只掷一次、最多多放一次，完整重放整招（含段数与施招包装），不耗蓝／TP、不动冷却、不触发再动／再释放／九曲回针／击杀追加。
static func end_action(logic, u, skill) -> Array:
	var logs := []
	if not _active(logic):
		return logs
	var st := _store(logic)
	var f: Dictionary = st.act
	st.act = {}
	if int(st.depth) == 0 and not f.is_empty() and is_same(f.u, u):
		_confirm_harvest(f)
		st.last = {"u": u, "harvested": bool(f.harvested)}  # T240：追加出手打倒的再回斩获时认「这次行动回过没有」
		XTianqiQiyinEffects.fu_open(logic, u)  # T240 R1：七印开着时它的 end_action 已开过（同一人不重开）；七印 ENABLED 关着时由这里开，再释放／追加释放照样回斩获
	var uncap := XTianqiLedger.uncap_actions_on()
	var cast: Dictionary = st.get("recast_plan", {}) if uncap else f
	st.erase("recast_plan")
	if int(st.depth) > 0 or cast.is_empty() or not is_same(cast.u, u) or not (u is XActor) or not (skill is Dictionary) or skill.is_empty():
		return logs
	if logic.unleashed(u):
		return logs  # T977：普攻解放出来的招不引出再放
	var cast_skill: Dictionary = cast.skill if uncap else skill
	if not u.is_alive():
		return logs
	var has_tgts := not (cast.exec_targets as Array).is_empty() and not (cast.has("kamado") and (cast.kamado as Dictionary).is_empty()) if uncap else not (cast.targets as Array).is_empty()
	if not has_tgts:
		return logs
	# T960／T962：装备定向再次释放／追放子技／全体挂状态（含套装件与酒剑仙 5099/5105 搏命联动）。
	# 仅在主行动收尾（depth == 0 且非再释放区间）触发，走同一 replay_skill＋take_extra 熔断，绝不触发自己或二次付费／冷却／TP。
	if not XTianqiLedger.is_recast(logic):
		for rf in XTianqiGearBookFx.recasts_for(u, cast_skill):
			if not u.is_alive():
				break
			if str(rf.get("mode", "")) == "apply_state":
				var st_id := int(rf.get("state_id", 0))
				if st_id > 0:
					# T962 返修（P1-1）：把出招的人记成施加者，猛击之伤的面板部分才按他的物攻算（没记时会当成敌人自己挂的）。
					# 同一状态不分人叠层：同回合后挂的人接管，回合末只跳一次，按最后挂的人算
					var prev_acting = XImportedBalance.acting_battler()
					XImportedBalance.set_acting(u)
					for foe in logic.alive(logic.enemies):
						if XTianqiCombat.foe_lands(logic, u, foe, st_id):
							logic.sequence_add_state(foe, st_id)
					XImportedBalance.set_acting(prev_acting)
				continue
			var follow_t = null
			if str(rf.get("mode", "")) == "follow":  # T1032 碎骨：只追打一个活着的敌人；这一下打的是自己人就不触发
				follow_t = _follow_target(logic, cast)
				if follow_t == null or logic._float("tq_gear_follow") >= float(rf.chance):
					continue
			var rf_skill := XTianqiGearBookFx.recast_skill(rf, cast_skill)
			if rf_skill.is_empty():
				continue
			var rf_times := maxi(1, int(rf.get("n", 1)))
			var ec := float(rf.get("extra_chance", 0.0))
			if ec > 0.0 and logic._float("tq_gear_recast_extra") < ec:
				rf_times += 1
			var scope_ov := int(rf.get("scope_override", 0))
			var sub_cast := int(rf.get("cast_skill_id", 0)) > 0 or scope_ov > 0
			for _ti in range(rf_times):
				if not u.is_alive() or logic.alive(logic.enemies).is_empty():
					break
				if not XTianqiLedger.take_extra(logic, u, "gear.recast", true):
					break
				var rf_plan: Dictionary = cast
				if sub_cast:
					var sc := int(rf_skill.get("scope", 1))
					var alive_e: Array = logic.alive(logic.enemies)
					var rf_tgts := []
					if follow_t != null:
						rf_tgts = [follow_t]
					elif sc == 2:
						rf_tgts = alive_e.duplicate()
					elif sc in [3, 4, 5, 6]:
						var cnt := sc - 2
						for _ri in range(cnt):
							var idx := int(logic._int(0, alive_e.size() - 1, "tq_gear_recast_rnd")) if alive_e.size() > 1 else 0
							rf_tgts.append(alive_e[idx])
					else:
						rf_tgts = _recast_targets(logic, u, rf_skill, cast.get("exec_targets", cast.get("targets", [])), cast)
					if rf_tgts.is_empty():
						break
					rf_plan = {
						"u": u, "skill": rf_skill, "exec_targets": rf_tgts, "targets": rf_tgts,
						"is_seq": XActionSequence.has_sequence(rf_skill),
						"exec_hits": maxi(1, int(rf_skill.get("repeats", 1))),
						"main": rf_tgts[0], "countered": bool(cast.get("countered", false)), "extra": [],
					}
				var rf_from := logs.size()
				st.depth = int(st.depth) + 1
				if uncap:
					logs.append_array(_tagged(replay_skill(logic, u, rf_skill, rf_plan), "特效"))
				else:
					for t in rf_plan.get("targets", []):
						if t.is_alive():
							logs.append({"type": "action", "user": u, "skill": rf_skill, "views": logic.views(), "recast": true})
							var before_rf := XTianqiQiyinEffects.fu_snap(logic, u)
							logs.append_array(logic.mark_views([logic.apply(u, rf_skill, t)]))
							XTianqiQiyinEffects.fu_note(logic, u, before_rf)
				st.depth = int(st.depth) - 1
				if rf.has("then_state"):  # T1032：追加那一击打中谁就给谁挂；几率跟别的减益一样判（该系抗性＋状态抗性、免疫），首领回合减半由状态那一层管
					var prev = XImportedBalance.acting_battler()
					XImportedBalance.set_acting(u)
					for r in logs.slice(rf_from):
						if str(r.get("type", "")) != "hit" or not is_same(r.get("user"), u) or int(r.skill.get("id", 0)) != int(rf_skill.id) or r.get("missed", false) or r.get("evaded", false) or r.get("unused", false):
							continue
						var t = r.target
						if t.is_actor() or not t.is_alive():
							continue
						if XTianqiElementEffects.old_state_lands(logic, u, t, rf_skill, int(rf.then_state), r.get("best_row", {})) and XTianqiCombat.foe_lands(logic, u, t, int(rf.then_state)):
							logic.sequence_add_state(t, int(rf.then_state))
					XImportedBalance.set_acting(prev)
	if not u.is_alive() or u.is_attack(cast_skill):
		return logs
	if uncap and not can_recast_skill(logic, u, cast_skill):
		return logs
	var rc := XTianqiEcho.chance(u, XTianqiEcho.kind_of(cast_skill))
	if rc <= 0.0:
		return logs
	if logic._float("tianqi_affix_recast") >= rc / 100.0:
		return logs
	if not XTianqiLedger.take_extra(logic, u, "affix.recast", true):
		return logs
	st.depth = int(st.depth) + 1
	if uncap:
		logs.append_array(_tagged(replay_skill(logic, u, cast_skill, cast), XTianqiEcho.name_of(XTianqiEcho.kind_of(cast_skill))))
	else:
		for t in f.targets:
			if t.is_alive():
				logs.append({"type": "action", "user": u, "skill": cast_skill, "views": logic.views()})
				var before := XTianqiQiyinEffects.fu_snap(logic, u)  # T240：再释放打倒的记进七印的追加击倒窗口
				logs.append_array(logic.mark_views([logic.apply(u, cast_skill, t)]))  # 打完当场取画面快照（评审 v0.1 第 8 条）
				XTianqiQiyinEffects.fu_note(logic, u, before)
	st.depth = int(st.depth) - 1
	return logs


## 再放那一次在战斗记录里标明来路：「战技回响 · 招名」（T979，只影响显示）
static func _tagged(logs: Array, tag: String) -> Array:
	if not logs.is_empty() and str(logs[0].get("type", "")) == "action":
		logs[0]["tag"] = tag
	return logs


## T232：待定的斩获（序列 IMMORTAL 下打到 0 血的目标）在行动收尾认：有一个真倒下了、出手者还活着就回一次（一次行动只一次）；
## 不死、序列里被救回的不算。SEQ_KILLS 关着时 pending 恒空
static func _confirm_harvest(f: Dictionary) -> void:
	var pend: Array = f.get("pending", [])
	f.pending = []
	if bool(f.harvested) or pend.is_empty():
		return
	var u = f.u
	if not u.is_alive() or not pend.any(func(t): return t.is_dead()):
		return
	var p: Dictionary = view(u).get("p", {})
	if not p.has("harvest"):
		return
	f.harvested = true
	u.hp = minf(u.mhp, u.hp + XTianqiCombat.heal_amount(u, floorf(u.mhp * float(p.harvest) / 100.0), "kill"))
	u.mp = minf(u.mmp, u.mp + floorf(u.mmp * float(p.harvest) / 100.0))


## T240（XTianqiQiyinEffects.FOLLOW_KILLS）：追加出手（七印派生、再释放、技能追加释放）打倒了敌人，XTianqiQiyinEffects.followup_settle 调：
## 这次行动还没回过斩获、出手者还活着就回一次（一次行动仍只一次）
static func followup_harvest(logic, u) -> void:
	if not _active(logic) or not (u is XActor) or not u.is_alive():
		return
	var st := _store(logic)
	var last: Dictionary = st.get("last", {})
	if last.is_empty() or not is_same(last.u, u) or bool(last.harvested):
		return
	var p: Dictionary = view(u).get("p", {})
	if not p.has("harvest"):
		return
	last.harvested = true
	u.hp = minf(u.mhp, u.hp + XTianqiCombat.heal_amount(u, floorf(u.mhp * float(p.harvest) / 100.0), "kill", logic.state))
	u.mp = minf(u.mmp, u.mp + floorf(u.mmp * float(p.harvest) / 100.0))


## 回合结束：破绽、压制计时
static func end_turn(logic) -> void:
	XTianqiAlienAffix.end_turn(logic)  # 新异化词条：临终必死、带毒续毒
	if not _active(logic):
		return
	for b in _store(logic).units:
		var u: Dictionary = _store(logic).units[b]
		if int(u.expose_turns) > 0:
			u.expose_turns = int(u.expose_turns) - 1
		if int(u.suppress_turns) > 0:
			u.suppress_turns = int(u.suppress_turns) - 1
			if int(u.suppress_turns) == 0 and is_instance_valid(b):
				b.param_mark_dirty()


# ---- 消耗、异常、奖励 ----

## 技能消耗：全身合计最多 −cap_total%
static func cost(a, skill: Dictionary, c: Dictionary) -> Dictionary:
	var out := XTianqiAlienAffix.cost(a, skill, _cost(a, skill, c))  # 新异化词条「节俭」在别的减耗之后再乘
	var jp := XTianqiBrandRealm.skill_cost_pct(a)  # T681（3C 境支积沙）：技能消耗 -6%（西游档／关开关恒 0）
	if jp < 0 and skill != null and not skill.is_empty():
		var m := maxf(0.0, (100.0 + float(jp)) / 100.0)
		return {"mp": maxi(0, floori(float(out.mp) * m)), "tp": maxi(0, floori(float(out.tp) * m))}
	return out


static func _cost(a, skill: Dictionary, c: Dictionary) -> Dictionary:
	if not ENABLED or not (a is XActor) or skill == null or skill.is_empty():
		return c
	var cap := float(XTianqiAffixTable.affix("skill_cost").get("cap_total", 50))
	var base_pct := _pv(a, "skill_cost")
	var sig_mp := XTianqiSuits.elem_spell_mp_cost_pct(a, skill)  # T778（#6 秘术绸缎 4 件）：耗蓝元素法术蓝耗 -15% 并入词条 skill_cost 池封顶
	var mp_pct := minf(base_pct + sig_mp, cap)
	var tp_pct := minf(base_pct, cap)
	if mp_pct <= 0.0 and tp_pct <= 0.0:
		return c
	return {"mp": maxi(0, floori(float(c.mp) * (1.0 - mp_pct / 100.0))), "tp": maxi(0, floori(float(c.tp) * (1.0 - tp_pct / 100.0)))}


## 异常抵抗：角色被附加有害状态（不含战斗不能）的几率乘数
static func state_rate(b, id: int) -> float:
	if not ENABLED or not (b is XActor) or id == DEATH_STATE:
		return 1.0
	var m := _pv(b, "state_resist")
	if m == 0.0 or m == 1.0 or not XSmartAI.harmful_state(id):
		return 1.0
	return m


## 物品掉落：全队（上场＋助力位）相加
static func drop_mult(logic) -> float:
	var ms := _reward_members(logic)
	return 1.0 + party_sum(ms, "drop_rate") / 100.0 if not ms.is_empty() else 1.0


## 本场全队（开战时记的上场＋助力位）；本场数据已清时按出战栏现算
static func _reward_members(logic) -> Array:
	if _active(logic):
		return _store(logic).members
	if logic != null and on(logic.state):
		return members(logic.state)
	return []


## 阅历：经验、金钱 ×(1＋全队合计%)
static func rewards(logic, out: Dictionary) -> void:
	var pct := party_sum(_reward_members(logic), "exp_gold")
	if pct <= 0.0:
		return
	out.exp = int(floorf(float(out.exp) * (1.0 + pct / 100.0)))
	out.gold = int(floorf(float(out.gold) * (1.0 + pct / 100.0)))
