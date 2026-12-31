class_name XDamage
extends RefCounted
## 伤害结算：移植自正式版 js/codex/runtime/installDamageElementRuntime.js v3（CodexDamage.calculate）。
## 首期精简：
## - 成长修正 growth 固定为 1（正式版的「五乘区预算软上限」/真气钩子未移植，见首期规格）。
## - 模块数值经 XModuleRegistry 的 damage.before；现有 orb-sets 仅走注册表。
## - 其余专属模块保持 pending，测试注入表不代表开放角色。damage.after 尚无资源提交宿主。
## - 混合模式（spec.mode == "mixed"）的物理/魔法权重按公式对 atk/mat 的偏导数估算，与原版相同。

const ACTIVE := [2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15]
## T449 回退开关：false＝回到 O-433 起 DECK 下物理招读无属性 0 增伤（物理增伤白写）
static var PHYS_AMP_ON_DECK := true
## T533（预算稿 v0.16 七.4／九.17，D290）：天启篇走角色卡公式的招，防御通过率按这一招的主属性算（原来一律拿物攻、魔攻算，吃生命／防御的招被压两遍）。
## 主属性值＝卡上权重加权平均 Σ(权重×属性)÷hit_weight（生命、魔法上限按标准线 ÷25 折，同 XTianqiSkills.hit_weight；协调 11-27 定 A）。回退：false＝照旧拿物攻／魔攻。
static var MAIN_STAT_PASS := true
## T534（预算稿 v0.16 九.20 甲，D290）：天启篇我方挨必中招（命中类型必中、结算没传 mode、不是真伤），老承伤率（原版装备、被动、状态的物理／魔法承伤 sparam 6／7）
## 取 min(1, max(物承, 魔承))：两个都减伤按减得少的算、有一个易伤就不减、易伤不带过来；这一支承伤穿透按 0；incomingMultiplier 照乘。敌人挨打、西游档不变。回退：false＝必中照旧 1。
static var CERTAIN_INCOMING := true
## T714（Kyo 12-05 事项 136）：西游档确认阶段若把原本非负的伤害候选算成负数，进入固定减伤前钳到 0（同原版 finishSettlement），
## 保留原本的属性吸收与治疗；仅西游档生效，天启篇与无存档静态参照零改动；false＝回退。
static var FIX_CONFIRM_NEG_CLAMP := true
## T889 量数用：真结算（不是预览）每一下回调一次通过率明细；游戏里恒空
static var pass_tap := Callable()
static var _formulas := {}


static func elements_data() -> Dictionary:
	var d = XDB.table("CodexDamageElements")
	return d if d is Dictionary else {"names": [], "affinities": {"actors": {}, "enemies": {}}, "edges": [], "skills": {}}


# ---- Structured formula entry; previews never own live mutation capabilities. ----
static func eval_formula(item: Dictionary, a: XBattler, b: XBattler, vars: Array) -> float:
	var guyu = XGuyu.formula(item, a, b, true)  # 谷雨 evalDamageFormula 包装：治疗按最大生命比例、绽放与终结按威力
	if guyu != null:
		return float(guyu)
	if a is XEnemy and not a.foe_line.is_empty():
		return float(XFormulaExecution.run_item(item, a, b, vars).value)  # T993：改招、回血都在 run_item 里分
	var program: Dictionary = item.damage.get("formulaProgram", {})
	if program.get("status") == "pure" and not XTianqiSkills.attack1_applies(item, a):  # T553：天启篇我方 1 号普攻走 run_item 里的物攻×1 分支（AI 估伤、预估同正式结算）
		XAlienBattle.push_formula(item, a, b, true)  # evalDamageFormula 包装（逆骨）
		var context := XFormulaContext.capture(a, b, vars, {}, int(item.id), program)
		XAlienBattle.pop_formula()
		if int(item.damage.type) in [1, 5] and a != b:
			for k in ["hp", "mhp"]:  # T996 返修2：同 XFormulaExecution._property
				if context.b.properties.has(k):
					context.b.properties[k] = XTianqiOpeningFold.unfolded_life(b, float(context.b.properties[k]))
		return XImportedBalance.formula_value(XFormulaProgram.evaluate(program, context, int(item.damage.type)).value, a, item)
	var out := XFormulaExecution.run_item(item, a, b, vars)  # run_item 里已按导入效果平衡缩放
	return float(out.value)


static func is_physical(item: Dictionary) -> bool:
	return int(item.get("hitType", 0)) == 1

static func is_magical(item: Dictionary) -> bool:
	return int(item.get("hitType", 0)) == 2

## 伤害类型（伤害计算的「物理／魔法／混合」）：CodexDamageElements 技能表写了 mode 认它，没写按命中类型（魔法攻击＝magical，其余 physical）。
## 正式结算 _calculate 起算的 mode 就是它（模块钩子之后还可能被改写）；破阵 1047／1048 天启篇按它判物理类（XTianqiElements.pozhen_class）
## skills_only（T322，T317 核查 P3-2）：先判是不是技能（有 stypeId），道具不查技能表（威德舍利 392、冰红茶 2892／2893 与带 mode 的技能同号）。
## 正式结算不传：原版 installDamageElementRuntime defaultFrame 取 spec 也不判是不是技能，照原版。
static func item_mode(item: Dictionary, skills_only := false) -> String:
	if skills_only and not item.has("stypeId"):
		return "magical" if is_magical(item) else "physical"
	if item.has(XTianqiAttackLine.MAG_KEY):
		return "magical"  # T881：魔攻高的人的 1 号普攻
	var spec: Dictionary = elements_data().skills.get(str(int(item.get("id", 0))), {})
	return str(spec.get("mode", "magical" if is_magical(item) else "physical"))


# ---- 元素 ----
static func affinity(b: XBattler) -> Array:
	var aff: Dictionary = elements_data().affinities
	var ids = null
	if b is XActor:
		ids = aff.actors.get(str((b as XActor).actor_id))
	elif b is XEnemy:
		ids = aff.enemies.get(str((b as XEnemy).enemy_id))
	var out := []
	for e in (ids if ids is Array else []):
		if ACTIVE.has(int(e)) and not out.has(int(e)):
			out.append(int(e))
	return out.slice(0, 2)

## 解析本次计算使用的战斗档：options.tianqi_logic 显式带 state 属性时严格认它（含 null），否则回落 XState.current
static func _context_save(options := {}):
	if options is Dictionary:
		var lg = options.get("tianqi_logic")
		if lg != null:
			var st = lg.get("state")
			if st is XState:
				return st
			if lg is Object and "state" in lg:
				return null
	return XState.current


static func matchup(element: int, body: Array, save_ctx = null, has_save_ctx := false) -> float:
	var ctx_save = save_ctx if has_save_ctx else XState.current
	if ctx_save != null and XTianqiElements.deck_on(ctx_save):
		return 1.0
	if not ACTIVE.has(element) or body.is_empty():
		return 1.0
	var edges: Array = elements_data().edges
	var product := 1.0
	for e in body:
		var forward := edges.any(func(p): return int(p[0]) == element and int(p[1]) == e)
		var backward := edges.any(func(p): return int(p[0]) == e and int(p[1]) == element)
		product *= 1.5 if forward else (0.75 if backward else 1.0)
	return pow(product, 1.0 / body.size())

static func action_elements(item: Dictionary, a: XBattler, options := {}) -> Array:
	var xmas_es := XXmasGearBattle.override_action_elements(item, a, options)
	if not xmas_es.is_empty():
		return xmas_es
	# installDamageElementRuntime：先取被动缓存的属性覆盖（dsPassiveSkill <DamageElements>），没有才用技能自带属性
	var id := int(a.passive_cache().get("damageElement", 0))
	if id == 0:
		id = int(item.damage.elementId)
	var we := XTianqiWeakC2B.element_of(item)  # 弱者专属词条 斯盖「变色龙」（T883）：这一份招转成的元素
	if we > 0:
		id = we
	var es: Array = a.attack_elements() if id < 0 else ([id] if id > 0 else [])
	es = es.duplicate()
	var multi: Array = item.get("yep", {}).get("multipleElements", [])
	es.append_array(multi)
	var king_e := XElementalKing.extra_element(item, a)
	var king_zero := false
	if king_e > 0:
		if es.is_empty():
			es.append(0)
			king_zero = true
		es.append(king_e)
	var out := []
	var ctx_save = _context_save(options)
	var tq_deck := ctx_save != null and XTianqiElements.deck_on(ctx_save)
	var keep_zero := (tq_deck and multi.has(0)) or king_zero
	for e in es:
		var ei := XTianqiElements.map_element_id(int(e), ctx_save) if tq_deck else int(e)
		if ((ei >= 1 and ei <= 15) or (keep_zero and ei == 0)) and not out.has(ei):
			out.append(ei)
	return out

## v0.62 conversionId：被动缓存的属性转换（<DamageElements>）只改目标承伤；宿傩 172 终式与 10234／10235 不算转换。
static func conversion_id(item: Dictionary, a: XBattler, options := {}) -> int:
	if a is XActor and a.actor_id == 172 and int(item.get("id", 0)) in [10234, 10235]:
		return 0
	var ctx_save = _context_save(options)
	var tq_deck := ctx_save != null and XTianqiElements.deck_on(ctx_save)
	var raw_id := int(a.passive_cache().get("damageElement", 0))
	var we := XTianqiWeakC2B.element_of(item)  # T883：同上，按转属算（弱点 ×125%，攻击方增伤照原属性）
	if we > 0:
		raw_id = we
	var id := XTianqiElements.map_element_id(raw_id, ctx_save) if tq_deck else raw_id
	return id if id >= 1 and id <= 15 else 0


## v0.62 originalElements：技能自身 damage.elementId（-1 取普攻属性）＋附加属性，不看属性转换。
static func original_elements(item: Dictionary, a: XBattler, options := {}) -> Array:
	if a is XActor and a.actor_id == 172 and int(item.get("id", 0)) in [10234, 10235]:
		return [13]
	var id := int(item.damage.elementId)
	var es: Array = a.attack_elements() if id < 0 else ([id] if id > 0 else [])
	es = es.duplicate()
	var multi: Array = item.get("yep", {}).get("multipleElements", [])
	es.append_array(multi)
	var king_e := XElementalKing.extra_element(item, a)
	var king_zero := false
	if king_e > 0:
		if es.is_empty():
			es.append(0)
			king_zero = true
		es.append(king_e)
	var out := []
	var ctx_save = _context_save(options)
	var tq_deck := ctx_save != null and XTianqiElements.deck_on(ctx_save)
	var keep_zero := (tq_deck and multi.has(0)) or king_zero
	for e in es:
		var ei := XTianqiElements.map_element_id(int(e), ctx_save) if tq_deck else int(e)
		if ((ei >= 1 and ei <= 15) or (keep_zero and ei == 0)) and not out.has(ei):
			out.append(ei)
	return out

## T449（D280）：DECK 把物理 1 转成无属性 0 后，攻击方增伤（elementAmplify、passiveELUP01、固定附加、独立乘区）改读物理那份。
## 只认映射前的原始属性里有 1 的招（原物理）；原本就是 0 的真无属性招不吃物理增伤。original=true 时照 original_elements 只看技能自身属性（不看被动属性覆盖）
static func deck_physical(item: Dictionary, a: XBattler, original := false, options := {}) -> bool:
	var ctx_save = _context_save(options)
	if not PHYS_AMP_ON_DECK or ctx_save == null or not XTianqiElements.deck_on(ctx_save):
		return false
	var id := 0 if original else int(a.passive_cache().get("damageElement", 0))
	if id == 0:
		id = int(item.get("damage", {}).get("elementId", 0))
	var es: Array = a.attack_elements() if id < 0 else [id]
	return es.has(1) or item.get("yep", {}).get("multipleElements", []).has(1)

## 战斗者相关的全部对象：特性对象＋技能（角色已学、敌人行动表）
static func objects(b: XBattler) -> Array:
	var out := []
	if SELF_RATE_FAST and not XTianqi.active(XState.current):
		for o in b.trait_objects() + b.skills():
			var dup := false
			for x in out:
				if is_same(x, o):
					dup = true
					break
			if not dup:
				out.append(o)
		return out
	for o in b.trait_objects() + b.skills():
		if not out.has(o):
			out.append(o)
	return out

static func _sum_yep(b: XBattler, field: String, e: int, objs: Array) -> float:
	var v := 0.0
	for o in objs:
		v += float(o.get("yep", {}).get(field, {}).get(str(e), 0.0))
	return v

## YEP_ElementCore Game_Action.itemMrf 的属性反弹（<Element Reflect x: +y%>，全游戏只有防具 4998）：行动的每个属性都加目标的反弹率，
## 不看命中类型（物理、必中也反弹，实测 mv_oracle/multi_element_probe）。数据里没有 <Bypass Element Reflect>。
static func element_reflect_rate(item: Dictionary, a: XBattler, t: XBattler, options := {}) -> float:
	var objs := _yep_objects(t)
	var rate := 0.0
	for e in action_elements(item, a, options):
		rate += _sum_yep(t, "elementReflect", int(e), objs)
	return rate

## YEP_ElementCore：增幅来自状态；角色另加装备、角色、职业。
## T900：只读窗口里同一名角色只拼一次（一段伤害要用三四遍，选招一次几十段）；窗口里有写入照样作废（同 O-348）。返回的数组只读，不许改
static func _yep_objects(b: XBattler) -> Array:
	if not (b is XActor and XActor.READ_MEMO and XActor._read_depth > 0):
		return _yep_objects_now(b)
	var m: Dictionary = (b as XActor)._read_memo()
	if m.has("yo"):
		if XActor.READ_VERIFY:
			(b as XActor)._read_verify("yep_objects", m.yo, _yep_objects_now(b))
		return m.yo
	var gen := XActor._read_gen
	var fresh := _yep_objects_now(b)
	if gen == XActor._read_gen:
		m.yo = fresh
	return fresh

static func _yep_objects_now(b: XBattler) -> Array:
	var objs := b.states()
	if b is XActor:
		var x := b as XActor
		# The actor lane supplies stat_equips for scoped weapon views (178).
		# Before that lane is merged, the legacy actor exposes only equip_list.
		var equips: Array = x.call("stat_equips") if x.has_method("stat_equips") else x.equip_list()
		objs = objs + equips + [x.data(), x.class_data()]
	return objs

static func own_bonus(a: XBattler, e: int) -> float:
	var objs := _yep_objects(a)
	var value: float = _sum_yep(a, "elementAmplify", e, objs)
	if a.is_actor():
		for m in a.passive_values("passiveELUP%02d" % e):
			value += XActor._num(m) / 100.0
	elif a is XEnemy:
		# 敌人没有 iteratePassiveSkill（dsPassiveSkill 只挂 Game_Actor）：原版 ownBonus 扫状态、敌人本身与行动表技能的备注（如 932 草中炎的 428「火焰增幅」）
		var seen := {}
		for o in a.states() + [(a as XEnemy).data()] + (a as XEnemy).skills():
			if seen.has(o):
				continue
			seen[o] = true
			for m in RegEx.create_from_string("(?i)<passiveELUP(\\d+)\\s*:\\s*([+-]?[\\d.]+)%?\\s*>").search_all(str(o.get("note", ""))):
				if int(m.get_string(1)) == e:
					value += float(m.get_string(2)) / 100.0
	return value + (1.0 + _sum_yep(a, "elementMagnify", e, objs)) - 1.0

## 虚空～风（11–15）：取 max(自身, 火～暗中最低的一项)
static func element_bonus(a: XBattler, e: int) -> float:
	var own := own_bonus(a, e)
	if e >= 11 and e <= 15:
		var common := INF
		for c in [2, 3, 4, 5, 6, 7, 8, 9]:
			common = minf(common, own_bonus(a, c))
		return maxf(own, common)
	return own

## CodexDamageHooks「orb-sets」（installNativeOrbRuntime）：角色用技能（含普通攻击）时，宝珠套装通用效果只取最高一套，
## 全部伤害 ×(1＋general%)，乘在 finalMultiplier 上；恢复类（伤害类型 3/4）在前面已分流，不受影响。
## 套装的技能专属加成（set.skills／rate）当前数据全为空，未接。
static func orb_set_multiplier(item: Dictionary, a: XBattler) -> float:
	if not (a is XActor) or not item.has("stypeId"):
		return 1.0
	var ax := a as XActor
	var eqs: Array = ax.equips.filter(func(e): return e == null or not XRimuru.is_suppressed_w93(ax, e)) if XRimuru.has_suppressed_w93(ax) else ax.equips
	var g := XOrbs.general_set(eqs)
	return 1.0 + float(g.get("general", 0.0)) / 100.0 if not g.is_empty() else 1.0

static func defense_rate(attack: float, defense: float) -> float:
	var a := maxf(0.0, attack)
	var d := maxf(0.0, defense)
	return 1.0 if a + d == 0.0 else maxf(0.05, a / (a + d))

## 防御通过率＋物魔伤害乘区（T530 抽成独立接口）。pass_att＝[物理侧攻击值, 魔法侧攻击值]，空＝照旧 a.atk／a.mat（T533 主属性见 pass_attack）
static func _calc_defense(a: XBattler, b: XBattler, mode: String, kind: String, weights: Array, frame: Dictionary, phys_rate: float, mag_rate: float, pass_att: Array = [], res_base := 0.0, foe_out: Array = [1.0, 1.0]) -> float:
	if res_base > 0.0:  # T889（D508）启封：通过率只看抗性和本层基准，不看攻击方任何属性（XTianqiResist）
		if ["true", "fixed", "percent"].has(kind):
			return weights[0] * float(frame.physicalDamageMultiplier) + weights[1] * float(frame.magicalDamageMultiplier)
		var r := XTianqiResist.rates(b, phys_rate, mag_rate, res_base)
		var p: float = weights[0] * float(r[0]) * float(foe_out[0])
		var m: float = weights[1] * float(r[1]) * float(foe_out[1])
		if mode == "mixed" and kind == "normal":
			return p * float(frame.physicalDamageMultiplier) + m * float(frame.magicalDamageMultiplier)
		return (p + m) * (weights[0] * float(frame.physicalDamageMultiplier) + weights[1] * float(frame.magicalDamageMultiplier))
	var pa: float = float(pass_att[0]) if pass_att.size() == 2 else a.atk
	var ma: float = float(pass_att[1]) if pass_att.size() == 2 else a.mat
	var defense := 1.0
	if not ["true", "fixed", "percent"].has(kind):
		defense = weights[0] * defense_rate(pa, b.def * maxf(0.0, phys_rate)) + weights[1] * defense_rate(ma, b.mdf * maxf(0.0, mag_rate))
	if mode == "mixed" and kind == "normal":
		return weights[0] * defense_rate(pa, b.def * maxf(0.0, phys_rate)) * float(frame.physicalDamageMultiplier) + weights[1] * defense_rate(ma, b.mdf * maxf(0.0, mag_rate)) * float(frame.magicalDamageMultiplier)
	return defense * (weights[0] * float(frame.physicalDamageMultiplier) + weights[1] * float(frame.magicalDamageMultiplier))


## T533：这一招算防御通过率用的攻击值 [物理侧, 魔法侧]；不改的返回 []（照旧 a.atk／a.mat）。
## 只管走角色卡公式的招（damage.formulaProgram＝XTianqiSkills 模块，或 T553 我方 1 号普攻），天启篇档、MAIN_STAT_PASS 开；原版公式、西游档一律 []。
## 两侧同一个主属性值：物理招对物防、魔法招对魔防仍由 mode 的权重决定（魔法 mode 只吃物攻的招＝物攻对魔防，协调 11-27 确认）。
static func pass_attack(item: Dictionary, a: XBattler, save_ctx = null, has_save_ctx := false) -> Array:
	var ctx_save = save_ctx if has_save_ctx else XState.current
	if not MAIN_STAT_PASS or ctx_save == null or not XTianqi.active(ctx_save):
		return []
	var d := card_damage_spec(item, a)
	if d.is_empty():
		return []
	var v := main_stat_value(d, a)
	if XTianqiBase.fold_on(a):  # T870：副属性不再拉低通过率；吃「攻击＋生命」的人加权平均本来更高，照旧（只消掉扣，不新增扣）
		v = maxf(v, main_stat_value(d, a, "B"))
	return [v, v]


## T533：走角色卡公式的招在卡上的 damage 段（玛莎 stat_swap 已换好）；不是卡公式返回 {}。T534 等后续卡要判「卡公式招」可直接用
static func card_damage_spec(item: Dictionary, a: XBattler) -> Dictionary:
	var d := {}
	if XTianqiSkills.attack1_applies(item, a):
		d = XTianqiSkills.attack1_damage(item)
	else:
		var program: Dictionary = item.get("damage", {}).get("formulaProgram", {})
		if str(program.get("status", "")) != "module" or program.get("module") != XTianqiSkills.MODULE:
			return {}
		var sp := XTianqiSkills.spec(int(item.get("id", 0)))
		if sp.has("heal") or not sp.get("damage") is Dictionary:
			return {}
		d = sp.damage
	var wp := XTianqiWeakAffix.proj_of(a, int(item.get("id", 0)))
	if wp.has("stat_swap"):
		d = d.duplicate()
		d.stats = XTianqiWeakAffix.swap_stats(d.get("stats", {"atk": 1}), wp.stat_swap)
	return d


## T533：主属性值。method "A"（产品口径）＝Σ(权重×属性)÷hit_weight；"B"（T870 起我方角色用）＝折算后权重最大的那一项 ÷ 折算倍数；
## 并列时物攻、魔攻优先，物攻魔攻并列取高的那项；最大项是敏捷、幸运时按 XTianqiBase.fold_rate 折成攻击。
## 生命、魔法上限的折算倍数读标准线 hp_mult／mp_mult（默认 25），max_of（露丝）记成权重 1 的一项，值取几项里最高的。
static func main_stat_value(d: Dictionary, a: XBattler, method := "A") -> float:
	var l: Dictionary = XTianqiBase.line_data().get("line", {})
	var stats: Dictionary = d.get("stats", {"atk": 1})
	var terms := []  # [名, 原始权重, 折算倍数, 属性值]
	for k in stats:
		var m := 1.0
		if str(k) == "mhp":
			m = float(l.get("hp_mult", 25))
		elif str(k) == "mmp":
			m = float(l.get("mp_mult", 25))
		terms.append([str(k), float(stats[k]), m, float(a.param(XTianqiSkills.STATS.find(str(k))))])
	if d.has("max_of"):
		var hi := 0.0
		for k in d.max_of:
			hi = maxf(hi, float(a.param(XTianqiSkills.STATS.find(str(k)))) * XTianqiBase.fold_solo(a, str(k)))  # T870：同 _formula，敏捷、幸运先折再比
		terms.append(["max_of", 1.0, 1.0, hi])
	if method == "B":
		var best: Array = []
		for t in terms:
			if t[1] <= 0.0:
				continue
			var tie: bool = not best.is_empty() and is_equal_approx(t[1] * t[2], best[1] * best[2])
			var main: bool = t[0] in ["atk", "mat"]
			if best.is_empty() or (not tie and t[1] * t[2] > best[1] * best[2]) or (tie and main and (not best[0] in ["atk", "mat"] or t[3] > best[3])):
				best = t
		if best.is_empty():
			return a.atk
		return float(best[3]) / float(best[2]) * (XTianqiBase.fold_rate(best[0]) if best[0] in ["agi", "luk"] and XTianqiBase.fold_on(a) else 1.0)
	var num := 0.0
	var den := 0.0
	for t in terms:
		num += float(t[1]) * float(t[3])
		den += float(t[1]) * float(t[2])
	return a.atk if den <= 0.0 else maxf(0.0, num / den)


## 承伤率（T530 抽成独立接口，供后续 T534 必中招承伤率直接接）
## certain（T534）：这一招是必中且结算没传 mode（_calculate 判好传进来），只在天启篇我方挨打时起作用
static func _calc_incoming(b: XBattler, physical: bool, magical: bool, kind: String, frame: Dictionary, certain := false, save_ctx = null, has_save_ctx := false) -> float:
	if certain and kind != "true" and not physical and not magical and certain_incoming_applies(b, save_ctx, has_save_ctx):
		return minf(1.0, maxf(0.0, maxf(b.pdr, b.mdr))) * maxf(0.0, frame.incomingMultiplier)  # 穿透按 0
	var incoming := 1.0
	if kind != "true" and (physical or magical):
		var i := 6 if physical else 7
		incoming = maxf(0.0, (b as XEnemy).incoming_sparam(i, save_ctx) if has_save_ctx and b is XEnemy else b.sparam(i))
	var pierce: float = frame.physicalIncomingPierce if physical else frame.magicalIncomingPierce
	if incoming > 0.0 and incoming < 1.0:
		incoming = 1.0 - (1.0 - incoming) * (1.0 - clampf(pierce, 0.0, 1.0))
	return incoming * maxf(0.0, frame.incomingMultiplier)


## T534：必中招吃老承伤率的守卫（开关开、天启篇档、挨打方是我方角色）
static func certain_incoming_applies(b: XBattler, save_ctx = null, has_save_ctx := false) -> bool:
	var ctx_save = save_ctx if has_save_ctx else XState.current
	return CERTAIN_INCOMING and b != null and b.is_actor() and ctx_save != null and XTianqi.active(ctx_save)


static func critical_multiplier_bonus(b: XBattler) -> float:
	var v := 0.0
	for o in _yep_objects(b):
		v += float(o.get("yep", {}).get("critMultBonus", 0.0))
	return maxf(0.0, v) if not b.is_actor() else v


# ---- 主流程 ----
## T813：没带 rawValue 的计算（预估、AI 估值、妖族挑猎物的逐个预演）里公式是 status＝pure 的（只读 VM，读不写）时也整段开只读窗口，
## 公式与乘区读同一份技能表、特性表（窗口里有已知写入照样当场作废，同 O-348）。回退：CALC_PURE_WINDOW = false（公式在窗口外求值，同原来）。
static var CALC_PURE_WINDOW := true

## 返回 {value, critical, breakdown}。options: critical(bool)、variance(bool，默认 true)、vars(Array)
## 异化逆骨：伤害钩子 enter 压的公式帧（physical 为否）覆盖整次计算
static func calculate(item: Dictionary, a: XBattler, b: XBattler, options := {}) -> Dictionary:
	XAlienBattle.push_formula(item, a, b, false)
	XActor.read_begin()  # 只读窗口缓存（O-348）：乘区只读双方的能力值、被动、特性；公式值已由 rawValue 传入或西游档利姆露纯只读公式（T780）时开窗口
	var windowed := options.has("rawValue") or XRimuru.use_read_window(item, a) or (CALC_PURE_WINDOW and str(item.get("damage", {}).get("formulaProgram", {}).get("status", "")) == "pure")
	if not windowed:
		XActor.read_end()
	var out := _calculate(item, a, b, options)
	if windowed:
		XActor.read_end()
	XAlienBattle.pop_formula()
	return out


static func _calculate(item: Dictionary, a: XBattler, b: XBattler, options := {}) -> Dictionary:
	var vars: Array = options.get("vars", [])
	var spec: Dictionary = elements_data().skills.get(str(int(item.id)), {})
	var cache: Dictionary = a.passive_cache()
	var ctx_save = _context_save(options)
	var kinds_on := XTianqiResist.kinds_on(ctx_save)  # T889（D511）：伤害只分物理、魔法、真实
	var mode := item_mode(item)
	var kind := str(options.get("kind", spec.get("kind", "normal")))
	var was_fixed := kinds_on and kind in ["fixed", "percent"]
	if kinds_on and not options.has("kind"):
		kind = XTianqiResist.kind_of(item, kind, ctx_save)
		var tp := XTianqiResist.type_of(item, ctx_save)
		if tp in ["physical", "magical", "mixed"]:
			mode = tp
	was_fixed = was_fixed and kind == "normal"
	var skill_pass: Dictionary = cache.get("skillPass", {}).get(int(item.id), {})
	var final_add := float(cache.get("globalHarmRi", 0.0))
	var critical_add := float(cache.get("critHarmRi", 0.0))
	if not a.is_actor():
		for o in objects(a):
			for m in XActor._scan(str(o.get("note", "")), "(?i)<(passiveHarmRi|passiveCrHarmRi)\\s*:\\s*([+-]?[\\d.]+)%?\\s*>"):
				if m[0].to_lower() == "passiveharmri":
					final_add += float(m[1]) / 100.0
				else:
					critical_add += float(m[1]) / 100.0
	var normal_add := 0.0
	for wt in cache.get("SkETypeHarmRi", {}):
		if a is XActor and (a as XActor).equip_list().any(func(e): return e.kind == "weapon" and int(e.wtypeId) == int(wt)):
			normal_add += float(cache.SkETypeHarmRi[wt])
	var dvup: Dictionary = cache.get("skillTypeDvup", {})
	if not dvup.is_empty():
		for t in XTianqiTierDvup.types_of(a, item, ctx_save):  # T939（D536）：启封按凡技／玄技／天技取，西游档照技能标签
			normal_add += float(dvup.get(str(t), 0.0))

	var ctx_tq := ctx_save != null and XTianqi.active(ctx_save)
	var tq_deck := ctx_save != null and XTianqiElements.deck_on(ctx_save)
	var dmg_type := int(item.damage.type)
	var pass_rate := float(skill_pass.get("rate", 0.0))
	if ctx_tq and pass_rate != 0.0 and XTianqiLedger.pool_on("POOL_SKILL_PASS"):  # 伤害加成总账期二：技能专属被动 rate 进①（normalAdd），不再当 skillMultiplier 起点
		normal_add += pass_rate
		pass_rate = 0.0
	var initial := {"mode": mode, "kind": kind, "skillMultiplier": maxf(0.0, 1.0 + pass_rate),
		"flatSkill": float(skill_pass.get("flat", 0.0)), "normalAdd": normal_add, "criticalAdd": critical_add,
		"elementAdd": {}, "elementMultiplier": {}, "flatMitigationAdd": {}, "finalAdd": final_add,
		"finalMultiplier": 1.0, "growthMultiplier": 1.0, "settlementMultiplier": 1.0,
		"physicalDefenseRate": 1.0, "magicalDefenseRate": 1.0, "physicalDamageMultiplier": 1.0, "magicalDamageMultiplier": 1.0,
		"flatMitigationRate": 1.0, "healingMultiplier": 1.0, "healingTaken": 1.0, "physicalIncomingPierce": 0.0, "magicalIncomingPierce": 0.0,
		"resistancePierce": 0.0, "incomingMultiplier": 1.0, "elements": null, "noElement": false, "categoryMax": false,
		"resistancePierceByElement": XXmasGearBattle.pierce_by_element(item, a, XLiuying.pierce_by_element(item, a, _resistance_pierce_by_element(a)), options)}  # T801 天灾圣诞树自然／寒冰 +30% 穿透；流萤赤染之茧：火穿透取 max(原值, 33)
	var registry: XModuleRegistry = options.get("moduleRegistry", XModuleRegistry.standard())
	var rm_cached: Dictionary = {} if options.has("_batch_report") else XRimuru.cached_before(item, a, b, options)
	var facts: Dictionary
	var report: Dictionary
	if options.has("_batch_report") or not rm_cached.is_empty():
		var br: Dictionary = options._batch_report if options.has("_batch_report") else rm_cached
		facts = br.facts
		report = {"available": true, "frame": (br.frame as Dictionary).duplicate(true), "trace": br.trace}
	else:
		facts = {"orbMultiplier": orb_set_multiplier(item, a) if not dmg_type in [3, 4] else 1.0}
		if ctx_tq and XTianqiLedger.pool_on("POOL_ORB"):
			facts.orbPooled = true  # 伤害加成总账期二：宝珠共鸣 ＋g 进③（finalAdd），不再乘 finalMultiplier；原版档不带这个键
		# Extra module facts are explicitly supplied value snapshots. The registered
		# orb fact belongs to this boundary and cannot be replaced by an option.
		var extras = XModuleRegistry.value_copy(options.get("moduleFacts", {}))
		if not extras is Dictionary:
			return _module_failure({"trace": [], "diagnostics": ["invalid_module_facts"]})
		facts.merge(extras)
		facts.merge(registry.capture_facts(item, a, b, options, facts))
		if ctx_tq and facts.get("race") is Dictionary and int(facts.race.get("race", -1)) >= 0 and XTianqiLedger.pool_on("POOL_RACE"):
			facts.race = facts.race.duplicate()
			facts.race.pooled = true  # 伤害加成总账期二：种族祝福 ＋q 进③（XRaceBattle.build 读它）；原版档不带
		var context := {"item": item, "subject": _module_snapshot(a), "target": _module_snapshot(b),
			"options": {"critical": options.get("critical", false), "preview": options.get("preview", not options.has("random"))},
			"facts": facts, "operationId": str(options.get("operationId", ""))}
		report = registry.dispatch("damage.before", context, initial)
	if not report.available:
		return _module_failure(report)
	var want_cap: bool = bool(options.get("_capture_report", false))
	var want_rm_store: bool = rm_cached.is_empty() and not options.has("_batch_report") and XRimuru._can_cache_before(item, a, b, options)
	var cached_self_rates: Array = []
	if options.has("_batch_report") and (options._batch_report as Dictionary).has("self_rates"):
		cached_self_rates = options._batch_report.self_rates
	elif not rm_cached.is_empty() and rm_cached.has("self_rates"):
		cached_self_rates = rm_cached.self_rates
	var batch_snap: Dictionary = {}
	if want_cap or want_rm_store:
		cached_self_rates = _self_rates(a, ctx_tq)
		batch_snap = {"frame": (report.frame as Dictionary).duplicate(true), "trace": report.trace, "facts": facts, "self_rates": cached_self_rates}
	if want_rm_store and not batch_snap.is_empty():
		XRimuru.store_before(item, a, b, options, batch_snap)
	var frame: Dictionary = report.frame
	mode = str(options.get("mode", frame.mode))  # Native explicit mode wins after hooks.
	frame.mode = mode
	kind = str(frame.kind)
	if dmg_type == 3 or dmg_type == 4:
		var healing := _healing(item, a, b, options, vars, frame)
		healing.moduleTrace = report.trace
		return healing

	var raw := maxf(0.0, float(options.rawValue) if options.has("rawValue") else eval_formula(item, a, b, vars))
	if kind == "settled" or XTianqiEnemyLine.settled(item, a):
		return {"value": XPower.js_round(raw), "critical": false, "breakdown": {"base": raw}, "moduleTrace": report.trace}
	# installDamageElementRuntime：initial＝raw＋flatSkill，技能再乘熟练度 masteryDamage（mastered）；masteryRate 也乘进元素固定增伤
	var mastery_base := raw + float(frame.flatSkill)
	var mastered := XSkillMastery.damage(item, a, mastery_base) * XTianqiSkillPeak.effect_mult(item, a, options)  # T884：13 级新效果乘在等级这一层
	var mastery_rate := mastered / mastery_base if mastery_base != 0.0 else 1.0
	var basis := maxf(0.0, mastered * float(frame.skillMultiplier))
	var weights := [0.0, 1.0] if mode == "magical" else [1.0, 0.0]
	if mode == "mixed":
		weights = _mixed_weights(item, a, b, vars)
	var res_logic = options.get("tianqi_logic", XAlienBattle.active_logic()) if ctx_tq else null
	var res_base := XTianqiResist.base_of(XTianqiResist.current_floor(res_logic, ctx_save)) if ctx_tq and XTianqiResist.on(ctx_save) else 0.0  # T889：＞0＝启封新公式
	var foe_out: Array = (XTianqiResist.fixed_out(res_logic, a, b) if was_fixed else XTianqiResist.foe_out(res_logic, a, b)) if res_base > 0.0 else [1.0, 1.0]
	var pass_att := pass_attack(item, a, ctx_save, true) if res_base <= 0.0 else []  # T533：旧公式里卡公式招按主属性算通过率（空＝照旧物攻／魔攻）；新公式不看攻击方，整段不进
	var defense := _calc_defense(a, b, mode, kind, weights, frame, float(frame.physicalDefenseRate), float(frame.magicalDefenseRate), pass_att, res_base, foe_out)

	var race := _race_factors(a, b)
	if ctx_tq and race.multiplier != 1.0 and XTianqiLedger.pool_on("POOL_ENEMY_RACE"):  # 伤害加成总账期二：<EnemyRaceBo> 进③
		frame.finalAdd = float(frame.finalAdd) + race.multiplier - 1.0
		race.multiplier = 1.0
	var suit_add := XTianqiLedger.suit_confirm_add(a, b, dmg_type) if ctx_tq and dmg_type in [1, 2, 5, 6] else 0.0
	if suit_add != 0.0:  # 伤害加成总账期二：原版套装状态确认阶段「结果 ×k」改成 ＋(k−1) 进③（确认阶段那一步对敌人的伤害不再乘）
		frame.finalAdd = float(frame.finalAdd) + suit_add
	var live: Dictionary = XTianqiLedger.live_confirm_add(a, b, dmg_type, item, bool(options.get("critical", false)), vars) if ctx_tq and dmg_type in [1, 2, 5, 6] else {"add": 0.0, "nine": 0.0}
	if live.add != 0.0:  # 期四 live 增伤归池（T185 样板、T187 铺开，POOL_LIVE）：确认阶段「结果 ×k」归池改成 ＋add% 进③
		frame.finalAdd = float(frame.finalAdd) + float(live.add)
	frame.criticalAdd = float(frame.criticalAdd) + float(live.get("crit", 0.0))  # T205：live 暴击专属段进④（爆伤池）
	if ctx_tq and (XTianqiLedger.CAP_NINE or XTianqiLedger.SPLIT_CAPS or XTianqiLedger.SECRET_CAP) and b is XEnemy:  # 伤害加成总账：九线分池（T530 SPLIT_CAPS）＋秘籍格每本封顶（SECRET_CAP）＋旧九线合用封顶（CAP_NINE，T687 起默认关）
		XTianqiLedger.apply_nine_cap(item, a, frame, cache, {"race": XTianqiLedger.hook_bonus(report.trace, "race-blessings"), "orb": XTianqiLedger.hook_bonus(report.trace, "orb-sets"), "suit": suit_add, "live": live.nine, "live_books": live.get("books", {}), "save": ctx_save})
	if ctx_tq:
		frame.finalAdd = float(frame.finalAdd) + XTianqiBrandRealm.final_add(a, b, dmg_type)  # T676（3B 劫火）：HP<30% 伤害 +10% 进终伤池，增量记境支（西游档／关开关恒 0）
		frame.normalAdd = float(frame.normalAdd) + XTianqiBrandRealm.daofa_skill_add(a, b, dmg_type)  # T681（3C 道法本命兵）：指定武器技能伤 +10%（锋骨×1.5、问天+30%）进技能伤池（西游档／关开关恒 0）
		XTianqiBrandRealm.apply_daofa_element_add(a, b, dmg_type, frame)  # T681（3C 道法灵根）：指定元素伤 +10%（问天+30%）进元素池（西游档／关开关无操作）
		frame.normalAdd = float(frame.normalAdd) + XTianqiRunewordSigs.normal_add(a, b, item, options)  # T680（2L～2O 符文之语招牌条件增伤）：全部进全伤池，不新开乘区（西游档／关开关恒 0）
		frame.criticalAdd = float(frame.criticalAdd) + XTianqiOrbSets.crit_dmg_add(a, item, options)  # T764（剑魄）：受敌攻击后下次物理攻击暴击伤害进④池，不新开乘区（西游档／关开关恒 0）
		frame.criticalAdd = float(frame.criticalAdd) + XTianqiBreaker.target_crit_dmg_add(a, b, options)  # T773 C2（点星铳星标）：全队暴伤 +15% 进④池（西游档／关开关恒 0）
		var xd_pouxu := XTianqiGear.xiandao_pouxu_damage(a, options)  # T790（D347）：仙道模式 5198 破虚（State 1223 前 3 回合全伤 +20%/爆伤 +25%，第 4 回合起常驻全伤 +8%；西游档／关开关空）
		if not xd_pouxu.is_empty():
			frame.finalAdd = float(frame.finalAdd) + float(xd_pouxu.final)
			frame.criticalAdd = float(frame.criticalAdd) + float(xd_pouxu.crit)
	var critical: bool = options.get("critical", false)
	var critical_base := 1.5 + critical_multiplier_bonus(a)
	var critical_mult := maxf(1.0, critical_base + float(frame.criticalAdd)) if critical else 1.0
	if ctx_tq:
		critical_mult = XTianqiElementEffects.crit_mult(a, critical_mult)  # 天启篇元素效果（T480）遮蔽锋芒：暴击多出的部分 −33%（没挂恒原值）
		if critical:
			critical_mult -= XTianqiWeakC2B.crit_cut(options.get("tianqi_logic"), a, critical_mult)  # 弱者专属词条 涅斐莉「强袭之力」（T883）：必暴那一招暴击伤害加成打折
	var final_mult := maxf(0.0, 1.0 + float(frame.finalAdd)) * maxf(0.0, float(frame.finalMultiplier))
	var normal_mult := maxf(0.0, 1.0 + float(frame.normalAdd))
	var xmas_locked := XXmasGearBattle.locked_elements(item, options)
	var xmas_assim := XXmasGearBattle.assimilation_on(item, a, options)
	var eff_no_element: bool = frame.noElement and not xmas_assim
	var explicit = options.get("elements", frame.elements)
	if explicit == null and not xmas_locked.is_empty():
		explicit = xmas_locked
	var es: Array = explicit if explicit != null else action_elements(item, a, options)
	if eff_no_element: es = [0]
	if es.is_empty():
		es = [0]
	if ctx_tq:
		es = XTianqiBreaker.extra_elements(a, b, item, es, eff_no_element)  # T773 C2（燃霜）：尊重 frame.noElement，仅允许属性的直击追加火／冰候选（西游档原样）
	# v0.62：属性转换时攻击方增伤、固定附加与独立乘区逐项按原属性，目标侧（抗性、克制、固定减伤）按转换后属性；多候选取最高
	var originals := []
	if xmas_assim:
		es = [XXmasGearBattle.choose_assimilation_element(b, frame, kind, options)]  # T801 霜木同化：覆盖原元素与普通单系转换，按目标两系有效抗性低者择定自然(6)／寒冰(3)
	elif explicit == null and not frame.noElement and conversion_id(item, a, options) != 0:
		originals = original_elements(item, a, options)
		if originals.is_empty():
			originals = [0]
	var physical := mode == "physical" if options.has("mode") else is_physical(item)
	var magical := mode == "magical" if options.has("mode") else is_magical(item)
	var incoming := 1.0
	if not (kinds_on and kind != "true" and not options.has("mode") and (mode != "mixed" or int(item.get("hitType", 0)) == 0)):
		incoming = _calc_incoming(b, physical, magical, kind, frame, int(item.get("hitType", 0)) == 0 and not options.has("mode"), ctx_save, true)  # T534：必中招（没传 mode）
	else:  # T889（D511）：承伤率跟抗性一样按归的类型取，命中只管躲不躲得掉（接替 T534 的「两项取低」，T534 开关只在归类关着时起作用）；混合招有命中类型的照旧，必中的按两份占比
		incoming = (weights[0] * _calc_incoming(b, true, false, kind, frame, false, ctx_save, true) if weights[0] != 0.0 else 0.0) + (weights[1] * _calc_incoming(b, false, true, kind, frame, false, ctx_save, true) if weights[1] != 0.0 else 0.0)  # T900：占比 0 的那一半不算
	var guard := 1.0 if kind == "true" else (1.0 / (2.0 * b.grd) if b.is_guard() else 1.0)
	var growth := maxf(0.0, frame.growthMultiplier) * XZhenqi.damage_mult(a, b, options)
	var tianqi := XTianqiCombat.damage_mult(a, b) if ctx_tq else 1.0  # 天启篇档位出伤／承伤、弱者协力、助力位光环（独立乘区，只乘一次；原版档恒 1）
	if ctx_tq and dmg_type in [1, 5] and b is XEnemy:  # T996：真实伤害、怪打怪跟别的伤害不一样，怪双承伤 2→1 之后单独折
		tianqi *= XTianqiNoX6.incoming_fix(a, kind != "true" and (physical or magical or (kinds_on and not options.has("mode"))))
	if ctx_tq and dmg_type in [1, 5]:
		tianqi *= XTianqiElementEffects.out_mult(a)  # 天启篇元素效果（T480）浸湿：造成的伤害 −11%（没挂恒 1）
		tianqi *= XTianqiBrand.taken_mult(b, a)  # 天启篇烙印破防＋境底承伤＋3B 迎锋／定形／不移（只生命伤害、吸取；开关关着恒 1）
		tianqi *= XTianqiRunewordSigs.out_mult(a, item, options) * XTianqiRunewordSigs.taken_mult(b, kind, options)  # T680（2L～2O 石心／破晓缩减与守护之魂／庇护阵／石心／盾碎承伤减免；西游档／关开关恒 1）
		tianqi *= XTianqiWeakB2A.out_mult(item, b)  # T882（弱者专属词条 橙的炮火八成、鼬的双龙主次；没换形态恒 1）
		tianqi *= XTianqiWeakB1C.taken_mult(b)  # T857（弱者专属词条 白起）：每欠 1 点杀气受到的伤害 +5%（没欠、西游档恒 1）
		tianqi *= XTianqiSuits.taken_mult(b)  # T778（2D 招牌套红魔 3 件自身受伤害 +15%；西游档／关开关恒 1）
		tianqi *= XTianqiRelicFx.taken_mult(b, a, item)  # T1022：专属法宝减伤（余读、电磁障、五绝护体、生门；没有恒 1）
		tianqi *= XTianqiSkills.state_taken_mult(b)  # T881：状态行 taken_pct（诛仙舍身剑·燃血 +50%；没挂恒 1）
	var tq_elem := tq_deck and b is XEnemy
	var conv_e := 0 if (explicit != null or frame.noElement) else conversion_id(item, a, options)
	var orig_list := originals if not originals.is_empty() else ([] if explicit != null or frame.noElement else original_elements(item, a, options))
	# 多属性取最有利的一个候选（installDamageElementRuntime）。<Multi-Element Rule: …> 被它接管，原版改五种规则数值都不变（multi_element_probe）。
	var best := {}
	var best_idx := -1
	var best_ctx := {}
	var cands := []
	var hp_type := int(item.get("damage", {}).get("type", 0)) in [1, 5]  # 去全队 ×6 只动 HP 伤害、HP 吸取（XTianqiNoX6）
	var deck_phys: bool = not eff_no_element and not xmas_assim and explicit == null and deck_physical(item, a, not originals.is_empty(), options)  # T449：DECK 下原物理招的无属性候选读物理增伤
	var no_enemy_flat := ctx_tq and b is XEnemy and XTianqiLedger.no_enemy_flat_mit_on()
	for raw_e in es:
		var e := XTianqiElements.map_element_id(int(raw_e), ctx_save) if tq_deck else int(raw_e)
		for oe0 in (originals if not originals.is_empty() else [e]):
			var oe: int = 1 if deck_phys and int(oe0) == 0 else int(oe0)  # 攻击方侧（增伤、固定附加、独立乘区、明细）用的属性
			var resistance := 1.0
			var absorb := false
			var tq_kind := ""
			if kind != "true" and e != 0:
				if tq_elem:
					var is_conv := conv_e != 0 and conv_e == e and not orig_list.has(e)
					var er := XTianqiElements.element_rate_for(b, e, is_conv, options.get("tianqi_logic"), options, ctx_save)
					resistance = XTianqiRunewordSigs.apply_ritual(a, float(er.base), str(er.kind), options)  # T680（2N 祭礼）：无视目标 10% 元素抗性，不穿免疫（西游档／关开关原样）
					resistance = XTianqiElements.with_foe_states(b, e, resistance)  # T943：我方挂的元素承伤，跟抗性加在一起
					resistance = XTianqiBreaker.apply_elem_res_down(b, e, resistance, options)  # T773 C2（余烬枝）：对应系元素抗性 −10%，不穿免疫
					if resistance > 0.0:
						resistance *= XTianqiSuits.dark_vuln_mult(b, e, options)  # T778（2D 云压套装）：目标受黑暗伤 +10%（首领减半，不穿免疫）
					tq_kind = str(er.kind)
				else:
					var raw_res := XBattler.element_rate_in(b, e, ctx_save)
					resistance = (1.0 if XGuardianRework.neutral(b) else XGuardianRework.resistance(b, raw_res)) if ctx_tq else raw_res  # 守层者一刀切抗性折进血量（O-402 ELEM）
					absorb = resistance < 0.0
					resistance = apply_resistance_pierce(resistance, frame, e)
					if not absorb and resistance > 0.0:
						resistance *= XXmasGearBattle.incoming_element_mult(b, e, options)  # T801 雪绒护手：受到寒冰(3)伤害降低（西游档、非吸收）
					if ctx_tq and not absorb and b is XEnemy:
						resistance = XTianqiRunewordSigs.apply_ritual(a, resistance, "", options)
						resistance = XTianqiBreaker.apply_elem_res_down(b, e, resistance, options)  # T773 C2（余烬枝）
						if resistance > 0.0:
							resistance *= XTianqiSuits.dark_vuln_mult(b, e, options)  # T778（2D 云压套装）：目标受黑暗伤 +10%（首领减半，不穿免疫）
					if ctx_tq and not absorb and b is XActor and XTianqiAffixBattle.RESIST_PER_ELEMENT:
						resistance *= XTianqiAffixBattle.element_resist_mult(b, e)  # T530（九.19 甲）：随机词条元素抗性并入各自一系，双系招取伤害大的候选
			elif kind != "true" and tq_elem and oe == 1:  # T943：牌组下物理转成无属性，原物理招照吃我方挂的物理承伤
				resistance = XTianqiElements.with_foe_states(b, 1, 1.0)
				if resistance != 1.0:
					tq_kind = "neutral"  # 不是弱点，别让「有效度 > 1」的判断当成弱点
			var def_info := {}
			var cand_defense := defense
			if no_enemy_flat and a is XActor and not ["true", "fixed", "percent"].has(kind):
				def_info = XTianqiLedger.def_ignore_summary(a, b, oe if oe > 0 else e, frame, report.trace, facts, item, options)
				if bool(def_info.get("active", false)):
					cand_defense = _calc_defense(a, b, mode, kind, weights, frame, float(def_info.eff_p_rate), float(def_info.eff_m_rate), pass_att, res_base, foe_out)
			var match_rate: float = 1.0 if kind == "true" or tq_elem else matchup(e, affinity(b), ctx_save, true)
			var bonus: float = 1.0 if eff_no_element or (not originals.is_empty() and oe <= 0) else _module_element_bonus(a, oe, frame)
			var flat_element := 0.0 if eff_no_element or (not originals.is_empty() and oe <= 0) else _sum_yep(a, "elementAmplifyN", oe, _yep_objects(a))
			var cand_normal_mult: float = maxf(0.0, normal_mult + (XTianqiRunewordSigs.open_card_add(a, b, tq_kind, resistance, options) + XTianqiBreaker.weak_hit_add(a, b, e, tq_kind, resistance, options, item) if ctx_tq else 0.0))  # T680（2O 扉页）／T773 C2（燃霜火冰弱点增伤进①池）
			var multiplied: float = (basis + flat_element * mastery_rate * float(frame.skillMultiplier)) * cand_normal_mult * bonus * race.multiplier * final_mult * (1.0 if absorb else growth)
			var crit: float = 1.0 if absorb else critical_mult
			var before_fixed: float = multiplied * cand_defense * match_rate * absf(resistance) * incoming * crit
			var race_flat: float = 0.0 if no_enemy_flat else race.flat
			var flat: float = 0.0 if kind == "true" else _flat_mitigation(a, b, e, frame, ctx_tq) + race_flat
			if ctx_tq and not absorb and hp_type:
				flat *= XTianqiNoX6.flat_unit(a, b)  # 去全队 ×6：HP 伤害、吸取的固定减伤在确认阶段之后扣，跟着缩 1/6 才和原来等价（O-470）；MP 照旧 ×6、不缩
			var independent: float = 1.0 if absorb else _independent(a, item, oe, frame, cached_self_rates, ctx_tq)
			var suit_mult: float = 1.0 if not ctx_tq or absorb or not hp_type else XTianqiSuits.attack_mult(a, b, oe, item, options, mode)  # T529／T778：攻类模板套与 2D 招牌套单独乘、同区相加、混穿逐招（西游档／开关关恒 1）
			var rw_mult: float = 1.0 if not ctx_tq or absorb or not hp_type else XTianqiRunewords.attack_mult(a, b, item)  # T675（2K，九.6 甲）：符文之语对口招单独乘（西游档／开关关恒 1）
			var rw_guard: float = 1.0 if not ctx_tq or absorb or not hp_type else XTianqiRunewords.guard_mult(b, options)  # T675（2K，核查 P3-1）：符文之语掩护（防御／替队友挡）承伤降低（西游档／开关关恒 1）
			var gross: float = 0.0 if resistance == 0.0 else maxf(0.0, before_fixed) * independent * suit_mult * rw_mult * rw_guard * guard * tianqi
			# 固定减伤（harmRe、种族减免）在 Confirm 之后、React 之前扣（apply_fixed_mitigation），这里只算扣之前的；吸收时照原版先扣
			var value: float = -maxf(0.0, before_fixed - flat) * guard * (XTianqiNoX6.heal_scale(b) if ctx_tq and hp_type else 1.0) if absorb else gross  # 天启篇：敌人被元素吸收的 HP 回血跟血量同缩（MP 不缩）
			var cand_rec := {"gross": value, "flat": flat, "resistance": resistance}
			cands.append(cand_rec)
			var row := {"element": e, "bonus": bonus, "defense": cand_defense, "matchup": match_rate, "resistance": resistance, "tianqiKind": tq_kind,
				"incoming": incoming, "terminal": final_mult, "normal": cand_normal_mult, "race": race.multiplier, "growth": 1.0 if absorb else growth,
				"critical": crit, "independent": independent, "guard": guard, "fixedMitigation": flat, "beforeFixed": gross, "value": value}
			if ctx_tq:
				row["origElement"] = oe  # T764：保留攻击侧原始元素号（DECK 下物理为 1）供宝珠共鸣按实际结算元素判定
				row["suit"] = suit_mult  # T530 R2（核查 P2-4）：套装模板乘区只在天启篇明细里出（西游档明细键不变）
				row["runeword"] = rw_mult  # T675（2K）：符文之语独立乘区只在天启篇明细里出（西游档明细键不变）
				row["runewordGuard"] = rw_guard  # T675（核查 P3-3）：符文之语掩护承伤乘区只在天启篇明细里出
			if ctx_tq and XTianqiLedger.detail_on():  # 伤害加成总账：五池明细（只加明细，天启篇档才有）
				var em := float(frame.elementMultiplier.get(str(oe), 1.0))
				row.merge(XTianqiLedger.pools(frame, oe, bonus / em if em != 0.0 else 0.0, normal_mult, crit, tianqi, race.multiplier, independent, suit_mult, rw_mult, rw_guard))
				if bool(def_info.get("active", false)):
					row["defIgnore"] = def_info
				if XTianqiBase.on() and not XTianqiBase.gaze_row().is_empty():  # T996：base_damage=1.0 时不再在伤害明细写「天启注视」行；仅回退 K!=1 时保留
					row["gaze"] = {"name": XTianqiBase.GAZE_NAME, "k": XTianqiBase.k_base()}
			if best.is_empty() or value > best.value:
				best = row
				if ctx_tq and XTianqiBreaker.on():
					best_idx = cands.size() - 1
					best_ctx = {"fe": flat_element, "bonus": bonus, "def": cand_defense, "mr": match_rate,
						"res": resistance, "inc": incoming, "crit": crit, "flat": flat, "ind": independent,
						"suit": suit_mult, "rw": rw_mult, "rwg": rw_guard, "absorb": absorb, "oe": oe}
	if ctx_tq and XTianqiBreaker.on() and not best.is_empty():
		var sw_add := XTianqiBreaker.elem_switch_add(a, b, item, int(best.element), options)  # T773 R2（P1-3 万象残页）：与实际伤害赢家共用元素口径，进①池
		if sw_add > 0.0:
			var new_norm := maxf(0.0, float(best.normal) + sw_add)
			var b_abs := bool(best_ctx.absorb)
			var b_res := float(best_ctx.res)
			var m2: float = (basis + float(best_ctx.fe) * mastery_rate * float(frame.skillMultiplier)) * new_norm * float(best_ctx.bonus) * race.multiplier * final_mult * (1.0 if b_abs else growth)
			var bf2: float = m2 * float(best_ctx.def) * float(best_ctx.mr) * absf(b_res) * float(best_ctx.inc) * float(best_ctx.crit)
			var g2: float = 0.0 if b_res == 0.0 else maxf(0.0, bf2) * float(best_ctx.ind) * float(best_ctx.suit) * float(best_ctx.rw) * float(best_ctx.rwg) * guard * tianqi
			var v2: float = -maxf(0.0, bf2 - float(best_ctx.flat)) * guard * (XTianqiNoX6.heal_scale(b) if hp_type else 1.0) if b_abs else g2
			best.normal = new_norm
			best.beforeFixed = g2
			best.value = v2
			if best_idx >= 0 and best_idx < cands.size():
				cands[best_idx]["gross"] = v2
			if XTianqiLedger.detail_on():
				var boe := int(best_ctx.oe)
				var em := float(frame.elementMultiplier.get(str(boe), 1.0))
				best.merge(XTianqiLedger.pools(frame, boe, float(best.bonus) / em if em != 0.0 else 0.0, normal_mult + sw_add, float(best.critical), tianqi, float(best.race), float(best.independent), float(best_ctx.suit), float(best_ctx.rw), float(best_ctx.rwg)), true)
	if not best.is_empty() and best.has("defIgnore"):
		var bdi: Dictionary = best.defIgnore
		if float(bdi.get("orb_p", 0.0)) > 0.0:
			var eff_v := float(bdi.get("orb_eff_p", 0.0)) if mode == "physical" else (float(bdi.get("orb_eff_m", 0.0)) if mode == "magical" else float(weights[0]) * float(bdi.get("orb_eff_p", 0.0)) + float(weights[1]) * float(bdi.get("orb_eff_m", 0.0)))
			var cap_v := bool(bdi.get("orb_capped_p", false)) if mode == "physical" else (bool(bdi.get("orb_capped_m", false)) if mode == "magical" else (bool(bdi.get("orb_capped_p", false)) and float(weights[0]) > 0.0) or (bool(bdi.get("orb_capped_m", false)) and float(weights[1]) > 0.0))
			XTianqiOrbSets.note_mifeng_ignore(a, float(bdi.get("orb_p", 0.0)), eff_v, cap_v, options)
	if ctx_tq and XTianqiLedger.auditing(a):  # 伤害加成总账守卫：单独相乘的口子都要能认出来源（只记、不改数）
		var self_rates := _self_rates(a, ctx_tq)
		XTianqiLedger.audit(item, a, report.trace, facts, {"skill_pass": maxf(0.0, 1.0 + pass_rate), "race": race.multiplier, "independent": float(self_rates[0]) * float(self_rates[1]), "suit": float(best.get("suit", 1.0))})
	if pass_tap.is_valid() and not bool(options.get("preview", false)) and not ["true", "fixed", "percent"].has(kind):
		pass_tap.call({"a": a, "b": b, "item": int(item.id), "weights": weights, "att": pass_att if pass_att.size() == 2 else [a.atk, a.mat], "res": [b.def, b.mdf],
			"rates": best.get("defIgnore", {"eff_p_rate": frame.physicalDefenseRate, "eff_m_rate": frame.magicalDefenseRate}), "pass": best.defense, "value": best.value})
	var settled: float = best.value
	if options.get("variance", true) and not options.get("preview", false):
		var steady := settled
		settled = apply_variance(settled, int(item.damage.variance), options.get("random"))
		settled += XTianqiWeakC2B.moon_shift(item, steady, settled)  # 弱者专属词条 嫦娥「阴晴圆缺」（T883）：浮动只取一半
	var out_value := XPower.js_round(settled)  # JS Math.round：负数的 .5 往大取整（roundf 会远离零）
	if settled > 0.0 and out_value == 0.0:
		out_value = 1.0
	var out_dict := {"value": out_value, "settled": settled, "critical": critical, "moduleTrace": report.trace, "breakdown": {"base": raw, "basis": basis, "weights": weights, "row": best, "candidates": cands,
		"criticalIf": maxf(1.0, critical_base + float(frame.criticalAdd))}}  # T282：暴击时的倍率（这次没暴击也给），智能 AI 求暴击期望用，不参与结算
	if want_cap and not batch_snap.is_empty():
		out_dict["_batch_report"] = batch_snap
	return out_dict


## 只读预览一段（T282，智能 AI 的统一估伤入口 XBattleEval.hit_value）：calculate(preview) → finish(不执行)，跟正式 _damage_value 同一条乘区链，
## 但不浮动、不传 random（混沌元素取第一档、不掷骰）、不挂状态、不记账。伤害加成总账守卫在这一段里静音（选招试算几百招不是真出手，
## 不该把来源违规记进 violations、也不该 push_error；真出手照常查）。返回结算值：正＝伤害，负＝回复／吸收。
## options 同 calculate（rawValue、vars、tianqi_logic、battleRound、critical、elements…），preview／variance 由这里定
static func preview_hit(item: Dictionary, a: XBattler, b: XBattler, options := {}) -> float:
	return float(preview_detail(item, a, b, options).value)


## 同 preview_hit，另给暴击倍率 criticalIf（暴击时 calculate 乘的那一项；伤害技没有 breakdown 时 1）、元素判定 tianqiKind、赢家元素 element（无伤害明细行时 0）与 hasRow
static func preview_detail(item: Dictionary, a: XBattler, b: XBattler, options := {}) -> Dictionary:
	var o := options.duplicate()
	o.preview = true
	o.variance = false
	o.erase("random")
	var guard := XTianqiLedger.GUARD
	XTianqiLedger.GUARD = false
	var res := calculate(item, a, b, o)
	var v := float(res.get("value", 0.0))
	var bd: Dictionary = res.get("breakdown", {})
	if bool(res.get("available", true)) and not bd.is_empty():  # 模块派发失败（_module_failure：value NAN、breakdown 空）不进 finish（T282 核查 P2-2）
		v = finish(res, item, a, b, false, {"variables": o.get("vars", [])})
	if not is_finite(v):
		v = 0.0
	XTianqiLedger.GUARD = guard
	var row: Dictionary = bd.get("row", {})
	var out := {
		"value": v,
		"criticalIf": float(bd.get("criticalIf", 1.0)),
		"tianqiKind": str(row.get("tianqiKind", "")),
		"element": int(row.get("element", 0)),
		"hasRow": not row.is_empty(),
	}
	if res.has("_batch_report"):
		out["_batch_report"] = res._batch_report
	return out


## 正式 executeDamage 的顺序：攻击方 Confirm → 固定减伤（onPreDamageStateEffects 的包装）→ 目标 React。
static func finish(res: Dictionary, item: Dictionary, a: XBattler, b: XBattler, execute := false, ctx := {}) -> float:
	# installDamageElementRuntime：HP 伤害／吸取被元素吸收时跳过攻击方 Confirm（普通回复仍照常）。
	var absorbed: bool = float(res.value) < 0.0 and int(item.damage.type) in [1, 5]
	var confirmed: float = res.value if absorbed else apply_state_effects(res.value, item, a, b, [], "confirm", execute, bool(res.get("critical", false)), ctx)
	var mitigated := apply_fixed_mitigation(confirmed, res)
	if execute:
		mitigated = XTusu.support_after(item, a, mitigated)  # 屠苏伤害钩子的 res.after：剑气、镇魂的上下限与成长加成（在挂状态之前）
	# installDamageElementRuntime 结算 part() 末尾的 result._after（伤害／治疗时挂状态，XBattleLogic._push_states），在 React 之前
	if execute and ctx.has("after_confirm"):
		ctx.after_confirm.call()
	var out := apply_state_effects(mitigated, item, a, b, [], "react", execute, bool(res.get("critical", false)), ctx)
	if a is XEnemy and not (b is XEnemy) and not absorbed and int(item.damage.type) in [1, 5]:
		out += XTianqiOpeningFold.flat_add(a, int(item.get("id", 0)))  # T996：直伤恒为 0、原来只靠减益附伤打人的招（西游档恒 0）
	# 敌人出伤倍率（XEnemy.output_scale；守层者按楼层重算攻击用，默认 1 不动）：只乘对我方的 HP 伤害／吸取
	if a is XEnemy and out > 0.0 and int(item.damage.type) in [1, 5]:
		var k: float = a.skill_scale(item)  # T239（D248 C）：守层者集火招单独倍率，其余同 output_scale
		if k != 1.0:
			out = roundf(out * k)
	if a is XEnemy and b is XEnemy and out > 0.0 and int(item.damage.type) in [1, 5] and XTianqiNoX6.foe_on_foe(b) != 1.0:
		out = maxf(1.0, roundf(out * XTianqiNoX6.foe_on_foe(b)))  # 去全队 ×6：敌人打敌人（混乱、魔法反射）不带 ×6，敌人血量缩了也跟着缩（O-470）
	if a is XEnemy and not a.foe_line.is_empty():
		out = XTianqiEnemyLine.cap_out(item, a, b, out)
	if execute and a is XEnemy and out > 0.0 and int(item.damage.type) in [1, 5]:
		a.dealt += out   # 量数用：守层者打出的伤害（扣血前，不受我方剩余血量截断）
	return out


## 正式 installDamageElementRuntime 的 entered 阶段：Confirm 之后的伤害按比例摊回各属性候选，各减固定减伤，取最大；
## 抗性 0 为 0，结果四舍五入。吸收（负值）与回复不在此扣（吸收已在 calculate 里扣过）。
static func apply_fixed_mitigation(amount: float, res: Dictionary) -> float:
	var row: Dictionary = res.get("breakdown", {}).get("row", {})
	var cands: Array = res.get("breakdown", {}).get("candidates", [])
	if row.is_empty() or cands.is_empty() or float(row.get("resistance", 1.0)) < 0.0:
		return amount
	if amount < 0.0:
		if FIX_CONFIRM_NEG_CLAMP and XState.current != null and not XTianqi.active(XState.current) and float(res.get("value", 0.0)) >= 0.0:
			amount = 0.0
		else:
			return amount
	var picked := float(row.get("value", 0.0))
	var scale := amount / picked if picked > 0.0 else 1.0
	var best := -INF
	for c in cands:
		if float(c.gross) < 0.0:
			continue
		var gross: float = float(c.gross) * scale if picked > 0.0 else amount
		var v: float = 0.0 if float(c.resistance) == 0.0 else maxf(0.0, gross - float(c.flat))
		best = maxf(best, v)
	return roundf(best) if best > -INF else amount


static func _healing(item: Dictionary, a: XBattler, b: XBattler, options: Dictionary, vars: Array, frame: Dictionary) -> Dictionary:
	var base := float(options.rawValue) if options.has("rawValue") else eval_formula(item, a, b, vars)
	if base < 0.0:
		base -= b.mhp * XTianqiSkillPeak.revive_add(a, item)  # T884：复活招 11～13 级
	var es := original_elements(item, a)  # v0.62：治疗只转换 HP 伤害，不看转换后的属性增伤
	var mult := 1.0
	if not es.is_empty():
		mult = 0.0
		for e in es:
			mult += _module_element_bonus(a, e, frame)
		mult /= es.size()
	var taken: float = maxf(0.0, frame.healingTaken) * maxf(0.0, b.rec)  # T1034：目标受疗合计，固定治疗值乘同一个数
	var value: float = base * mult * maxf(0.0, frame.healingMultiplier) * taken
	var eh := XTianqiNoX6.enemy_heal(item, a, b)  # 天启篇：敌人给敌人的绝对值回复跟血量同缩（O-470／O-469）
	if eh != 1.0:
		# T243 R1 P1-1：期四把公式固定底数换成了 b 生命上限的百分比（已含 1/6、守层者 k），这一截不再乘；只缩原公式剩下的属性项（如 a.mat×1000）
		var part := minf(XTianqiBase.skill_abs_part(item, a, b), absf(base))
		if part > 0.0:
			var abs_v := -part if base < 0.0 else part
			value = (value - abs_v * mult * maxf(0.0, frame.healingMultiplier) * taken) * eh + abs_v * mult * maxf(0.0, frame.healingMultiplier) * taken
		else:
			value *= eh
	# installDamageElementRuntime.healing：治疗被动在浮动与取整之前相乘。
	if value < 0.0 and a is XActor and not XGuyu.skip_heal_rate(item, a):  # 谷雨 applyPassiveHealRate 包装：泽苍生已算过
		for bonus in a.passive_values("passiveHEUP"):
			value *= 1.0 + float(bonus) * 0.01
	if value < 0.0 and a is XActor:
		value *= XTianqiSkillPeak.heal_mult(a, item)  # T884：治疗招 11～13 级（没到级恒 1）
		value *= XTianqiRunewords.heal_mult(a, item)  # T675（2K）：符文之语治疗量数段单独乘（西游档／开关关恒 1）
		value *= XTianqiBrandRealm.heal_out_mult(a, item)  # T681（3C 道法回春＋境支回澜）：施法者给出治疗加成（西游档／关开关恒 1）
	if options.get("variance", true) and not options.get("preview", false):
		value = apply_variance(value, int(item.damage.variance), options.get("random"))
	var rounded := XPower.js_round(minf(0.0, value))
	if int(item.damage.type) == 3 and value < 0.0 and XTianqiCombat.HEAL_REC_UNIFY and XTianqiCombat.on(_context_save(options)):
		rounded = minf(-1.0, rounded)
	if value < 0.0:
		# T1034：装备「每次主动治疗 +N」，浮动与取整之后加（西游档恒 0）。开刃·书是施法者的加成，后面整笔乘，这里先除掉
		var flat := XTianqiCombat.flat_heal(item, a, _context_save(options)) * taken
		rounded -= floorf(flat + 1e-9) / XTusu.book_rate()
		value -= flat / XTusu.book_rate()
	return {"value": rounded, "settled": value, "critical": false, "breakdown": {"base": base, "elementMultiplier": mult}}  # Math.round


static func apply_variance(value: float, variance: int, random: XRandomStream = null) -> float:
	if random == null:
		return value # Preview midpoint; never consume a live/global stream.
	var amp := floorf(maxf(absf(value) * variance / 100.0, 0.0))
	if amp >= 4294967295.0:
		# 幅度超过 2^32（伤害约 2.1e10 以上）：照原版 Math.randomInt(amp+1)＝floor(r×(amp+1))，用浮点算，int 装不下也不溢出
		var va := floorf(random.next_float("variance_a") * (amp + 1.0))
		var vb := floorf(random.next_float("variance_b") * (amp + 1.0))
		return value + (va + vb - amp) if value >= 0.0 else value - (va + vb - amp)
	var v := random.next_int_inclusive(0, int(amp), "variance_a") + random.next_int_inclusive(0, int(amp), "variance_b") - amp
	return value + v if value >= 0.0 else value - v


static func _mixed_weights(item: Dictionary, a: XBattler, b: XBattler, vars: Array) -> Array:
	var line := XTianqiEnemyLine.mixed_weights(item, a)
	if not line.is_empty():
		return line
	var base := eval_formula(item, a, b, vars)
	var vals := []
	for pid in [2, 4]:
		var proxy := _ParamProxy.new(a, pid)
		vals.append(maxf(0.0, eval_formula(item, proxy, b, vars) - base))
	var s: float = vals[0] + vals[1]
	return [vals[0] / s, vals[1] / s] if s > 0.0 else [0.5, 0.5]


## T900（O-待定）：智能选招一次要算几十段预览，启封这里原来每段都把双方全部对象两两深比较去重、再逐条正则。
## 对方没有种族号时怎么扫都加不出数，直接跳过；攻击方的 <EnemyRaceBo> 在只读窗口里每人只扫一次。结果不变。回退：RACE_SCAN_ONCE = false
static var RACE_SCAN_ONCE := true
static var _race_bo_re := RegEx.create_from_string("(?i)<EnemyRaceBo(\\d+)\\s*:\\s*([+-]?[\\d.]+)%?\\s*>")

## 攻击方身上的种族增伤 [[种族号, 比例]…]，次序同逐条扫
static func _race_boosts(a: XBattler) -> Array:
	var m = (a as XActor)._read_memo() if a is XActor and XActor.READ_MEMO and XActor._read_depth > 0 else null
	if m != null and m.has("rbo") and not XActor.READ_VERIFY:
		return m.rbo
	var gen := XActor._read_gen
	var out := []
	for o in objects(a):
		for x in _race_bo_re.search_all(str(o.get("note", ""))):
			out.append([int(x.get_string(1)), float(x.get_string(2)) / 100.0])
	if m != null and gen == XActor._read_gen:
		if m.has("rbo"):
			(a as XActor)._read_verify("race_boosts", m.rbo, out)
		m.rbo = out
	return out


static func _race_factors(a: XBattler, b: XBattler) -> Dictionary:
	var boost := 0.0
	var flat: float = 0.0
	var target_ids: Array = b.race_ids() if not b.is_actor() else []
	var source_ids: Array = a.race_ids() if not a.is_actor() else []
	var fast := SELF_RATE_FAST and not XTianqi.active(XState.current)
	if not fast and RACE_SCAN_ONCE:
		for x in (_race_boosts(a) if not target_ids.is_empty() else []):
			if target_ids.has(x[0]):
				boost += x[1]
	elif not fast or not target_ids.is_empty():
		for o in objects(a):
			var note := str(o.get("note", ""))
			if fast and note.findn("EnemyRaceBo") < 0:
				continue
			for m in XActor._scan(note, "(?i)<EnemyRaceBo(\\d+)\\s*:\\s*([+-]?[\\d.]+)%?\\s*>"):
				if target_ids.has(int(m[0])):
					boost += float(m[1]) / 100.0
	if (not fast and not RACE_SCAN_ONCE) or not source_ids.is_empty():
		for o in objects(b):
			var note := str(o.get("note", ""))
			if fast and note.findn("EnemyRaceRe") < 0:
				continue
			for m in XActor._scan(note, "(?i)<EnemyRaceRe(\\d+)\\s*:\\s*([+-]?[\\d.]+)\\s*>"):
				if source_ids.has(int(m[0])):
					flat += float(m[1])
	return {"multiplier": maxf(0.0, 1.0 + boost), "flat": maxf(0.0, flat)}


## v0.62 installDamageElementRuntime：攻击方的百分比穿透（DepassiveHarmReXX: N%，penetrateHarmRe.percent）
## 也作用于目标元素抗性，按元素记 0～100；只收正值。
static func _resistance_pierce_by_element(a: XBattler) -> Dictionary:
	var out := {}
	var pp: Dictionary = a.passive_cache().get("penetratePercent", {}) if a != null else {}
	for k in pp:
		var v := float(pp[k])
		if v > 0.0:
			out[int(k)] = clampf(v, 0.0, 100.0)
	return out


## applyResistancePierce：吸收（<0）不变；完全免疫（0）只有该元素穿透 ≥100% 才打破成 1；
## 0～1 之间与通用穿透（黄泉／镜流 resistancePierce）乘算：1-(1-r)(1-通用)(1-元素穿透)。
static func apply_resistance_pierce(resistance: float, frame: Dictionary, e: int) -> float:
	var by_element: Dictionary = frame.get("resistancePierceByElement", {})
	var pg := clampf(float(by_element.get(e, 0.0)), 0.0, 100.0)
	if not resistance > 0.0:
		if resistance != 0.0:
			return resistance
		return 1.0 if pg >= 100.0 else 0.0
	if resistance < 1.0:
		return 1.0 - (1.0 - resistance) * (1.0 - clampf(frame.resistancePierce, 0.0, 1.0)) * (1.0 - pg / 100.0)
	return resistance


static func _flat_mitigation(a: XBattler, b: XBattler, e: int, frame: Dictionary, ctx_tq := true) -> float:
	if ctx_tq and b is XEnemy and XTianqiLedger.no_enemy_flat_mit_on():
		# T530（v0.16 九.9 甲 / 附表二）：天启篇清敌人固定减伤（读时跳过不删数据），首领机制免伤（flatMitigationAdd＋名单内机制状态）不吃穿透
		return maxf(0.0, float(frame.flatMitigationAdd.get(str(e), 0.0)) + XTianqiLedger.boss_mech_state_flat(b, e))
	var target: Dictionary = b.passive_cache()
	var source: Dictionary = a.passive_cache()
	var value: float = float(target.get("harmRe", {}).get(e, 0.0)) + float(frame.flatMitigationAdd.get(str(e), 0.0))
	value = maxf(0.0, value - float(source.get("penetrateFixed", {}).get(e, 0.0)))
	return value * (1.0 - clampf(float(source.get("penetratePercent", {}).get(e, 0.0)), 0.0, 100.0) / 100.0) * maxf(0.0, frame.flatMitigationRate)


static func _independent(a: XBattler, item: Dictionary, e: int, frame: Dictionary, pre_rates: Array = [], ctx_tq := true) -> float:
	var rates := pre_rates if pre_rates.size() == 2 else _self_rates(a, ctx_tq)
	var pr: float = rates[0]
	var er: float = rates[1]
	var physical: bool = frame.mode == "physical" if frame.noElement else e == 1
	var category: float = maxf(pr, er) if frame.categoryMax and not frame.noElement else (pr if physical else 1.0) * (er if ACTIVE.has(e) else 1.0)
	return maxf(0.0, frame.settlementMultiplier * category)


## 原版独立乘区 <SelfPhysRate>／<SelfElemRate>：[物理, 元素] 各自连乘
## T780：预编译正则＋子串短路（天启篇已由 NO_SELF_RATE 早退，仅西游档生效）；SELF_RATE_FAST = false 退回逐次编译
static var SELF_RATE_FAST := true
static var _self_phys_re := RegEx.create_from_string("(?i)<SelfPhysRate:\\s*([\\d.]+)>")
static var _self_elem_re := RegEx.create_from_string("(?i)<SelfElemRate:\\s*([\\d.]+)>")

## T813：同一段备注解析出的倍率按备注原文记下（备注是数据表里的定值），一次行动多段时不再每段对二三十条长备注各做两次不分大小写查找。
## 记的是这条备注各自的 [物理, 元素] 倍率（没写＝null），连乘次序、取第一处匹配都同原写法。回退：SELF_RATE_MEMO = false。
static var SELF_RATE_MEMO := true
static var _self_rate_memo := {}

static func _self_rate_note(note: String) -> Array:
	var out := [null, null]
	if note.findn("SelfPhysRate") >= 0:
		var p := _self_phys_re.search(note)
		if p:
			out[0] = float(p.get_string(1))
	if note.findn("SelfElemRate") >= 0:
		var q := _self_elem_re.search(note)
		if q:
			out[1] = float(q.get_string(1))
	return out

static func _self_rates(a: XBattler, ctx_tq := true) -> Array:
	var pr := 1.0
	var er := 1.0
	if ctx_tq and XTianqiLedger.pool_on("NO_SELF_RATE"):  # 伤害加成总账期二：天启篇不读原版独立乘区
		return [pr, er]
	var fast := SELF_RATE_FAST and not (ctx_tq and XTianqi.active(XState.current))
	for o in objects(a):
		var note := str(o.get("note", ""))
		if fast and SELF_RATE_MEMO:
			var hit = _self_rate_memo.get(note)
			if hit == null:
				hit = _self_rate_note(note)
				if _self_rate_memo.size() >= 4096:
					_self_rate_memo.clear()
				_self_rate_memo[note] = hit
			if hit[0] != null:
				pr *= float(hit[0])
			if hit[1] != null:
				er *= float(hit[1])
		elif fast:
			if note.findn("SelfPhysRate") >= 0:
				var p := _self_phys_re.search(note)
				if p:
					pr *= float(p.get_string(1))
			if note.findn("SelfElemRate") >= 0:
				var q := _self_elem_re.search(note)
				if q:
					er *= float(q.get_string(1))
		else:
			var p := RegEx.create_from_string("(?i)<SelfPhysRate:\\s*([\\d.]+)>").search(note)
			var q := RegEx.create_from_string("(?i)<SelfElemRate:\\s*([\\d.]+)>").search(note)
			if p:
				pr *= float(p.get_string(1))
			if q:
				er *= float(q.get_string(1))
	return [pr, er]


# ---- 状态脚本（YEP BuffsStatesCore）：Confirm = 行动者的状态，React = 目标的状态 ----
## 转换器已把常见写法变成 {op: "mul", cond, k, round}；op == "js" 的尚未翻译，跳过并计数。
static func apply_state_effects(value: float, item: Dictionary, a: XBattler, b: XBattler, untranslated: Array = [], phase := "", execute := false, critical := false, ctx := {}) -> float:
	var c: Dictionary = ctx.duplicate()
	c.merge({"attacker": a, "defender": b, "item": item, "untranslated": untranslated, "execute": execute, "critical": critical}, true)
	for pair in [["confirm", a], ["react", b]]:
		if phase != "" and pair[0] != phase:
			continue
		c.value = value
		value = XStateEffects.run(pair[0], pair[1], c)
	return value


## 混合模式权重用：只把指定能力值放大 0.1%，其余照常。
class _ParamProxy:
	extends XBattler
	var src: XBattler
	var pid: int
	func _init(s: XBattler, p: int) -> void:
		src = s
		pid = p
	func param(i: int) -> float:
		return src.param(i) * (1.001 if i == pid else 1.0)
	func xparam(i: int) -> float:
		return src.xparam(i)
	func sparam(i: int) -> float:
		return src.sparam(i)
	func skillMasteryLevel(id: int) -> int:
		return src.skillMasteryLevel(id)
	func skillMasteryLevelOf(id: int) -> int:
		return src.skillMasteryLevelOf(id)


static func _module_element_bonus(a: XBattler, element: int, frame: Dictionary) -> float:
	return maxf(0.0, 1.0 + element_bonus(a, element) + float(frame.elementAdd.get(str(element), 0.0))) * float(frame.elementMultiplier.get(str(element), 1.0))

static func _module_snapshot(b: XBattler) -> Dictionary:
	return {"kind": "actor" if b.is_actor() else "enemy", "id": b.actor_id if b is XActor else b.enemy_id if b is XEnemy else 0,
		"hp": b.hp, "mp": b.mp, "tp": b.tp, "states": b.state_ids.duplicate()}

static func _module_failure(report: Dictionary) -> Dictionary:
	var diagnostic := ";".join(report.diagnostics)
	push_warning("damage module unavailable: " + diagnostic)
	return {"available": false, "value": NAN, "critical": false, "breakdown": {}, "diagnostic": diagnostic, "moduleTrace": report.trace}
