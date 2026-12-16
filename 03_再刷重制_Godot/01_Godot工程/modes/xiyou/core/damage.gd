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
## T714（Kyo 12-05 事项 136）：西游档确认阶段若把原本非负的伤害候选算成负数，进入固定减伤前钳到 0（同原版 finishSettlement），
## 保留原本的属性吸收与治疗；仅西游档生效，天启篇与无存档静态参照零改动；false＝回退。
static var FIX_CONFIRM_NEG_CLAMP := true
static var _formulas := {}


static func elements_data() -> Dictionary:
	var d = XDB.table("CodexDamageElements")
	return d if d is Dictionary else {"names": [], "affinities": {"actors": {}, "enemies": {}}, "edges": [], "skills": {}}


# ---- Structured formula entry; previews never own live mutation capabilities. ----
static func eval_formula(item: Dictionary, a: XBattler, b: XBattler, vars: Array) -> float:
	var guyu = XGuyu.formula(item, a, b, true)  # 谷雨 evalDamageFormula 包装：治疗按最大生命比例、绽放与终结按威力
	if guyu != null:
		return float(guyu)
	var program: Dictionary = item.damage.get("formulaProgram", {})
	if program.get("status") == "pure":
		XAlienBattle.push_formula(item, a, b, true)  # evalDamageFormula 包装（逆骨）
		var context := XFormulaContext.capture(a, b, vars, {}, int(item.id), program)
		XAlienBattle.pop_formula()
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
static func _yep_objects(b: XBattler) -> Array:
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
	var mode := item_mode(item)
	var kind := str(options.get("kind", spec.get("kind", "normal")))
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
	var item_types = item.get("meta", {}).get("SkillTypes")
	if item_types != null:
		var parsed = JSON.parse_string(str(item_types))
		for t in (parsed if parsed is Array else []):
			normal_add += float(cache.get("skillTypeDvup", {}).get(str(t), 0.0))

	var ctx_save = _context_save(options)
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
		"flatMitigationRate": 1.0, "healingMultiplier": 1.0, "physicalIncomingPierce": 0.0, "magicalIncomingPierce": 0.0,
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
	if kind == "settled":
		return {"value": XPower.js_round(raw), "critical": false, "breakdown": {"base": raw}, "moduleTrace": report.trace}
	# installDamageElementRuntime：initial＝raw＋flatSkill，技能再乘熟练度 masteryDamage（mastered）；masteryRate 也乘进元素固定增伤
	var mastery_base := raw + float(frame.flatSkill)
	var mastered := XSkillMastery.damage(item, a, mastery_base)
	var mastery_rate := mastered / mastery_base if mastery_base != 0.0 else 1.0
	var basis := maxf(0.0, mastered * float(frame.skillMultiplier))
	var weights := [0.0, 1.0] if mode == "magical" else [1.0, 0.0]
	if mode == "mixed":
		weights = _mixed_weights(item, a, b, vars)
	var defense := 1.0
	if not ["true", "fixed", "percent"].has(kind):
		defense = weights[0] * defense_rate(a.atk, b.def * maxf(0.0, frame.physicalDefenseRate)) + weights[1] * defense_rate(a.mat, b.mdf * maxf(0.0, frame.magicalDefenseRate))
	if mode == "mixed" and kind == "normal":
		defense = weights[0] * defense_rate(a.atk, b.def * maxf(0.0, frame.physicalDefenseRate)) * float(frame.physicalDamageMultiplier) + weights[1] * defense_rate(a.mat, b.mdf * maxf(0.0, frame.magicalDefenseRate)) * float(frame.magicalDamageMultiplier)
	else:
		defense *= weights[0] * float(frame.physicalDamageMultiplier) + weights[1] * float(frame.magicalDamageMultiplier)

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
	if ctx_tq and XTianqiLedger.CAP_NINE and b is XEnemy:  # 伤害加成总账期三：九线来源临时封顶（秘籍格单列、其余九线各池合计封顶；只扣超出的）
		XTianqiLedger.apply_nine_cap(item, a, frame, cache, {"race": XTianqiLedger.hook_bonus(report.trace, "race-blessings"), "orb": XTianqiLedger.hook_bonus(report.trace, "orb-sets"), "suit": suit_add, "live": live.nine, "live_books": live.get("books", {})})
	var critical: bool = options.get("critical", false)
	var critical_base := 1.5 + critical_multiplier_bonus(a)
	var critical_mult := maxf(1.0, critical_base + float(frame.criticalAdd)) if critical else 1.0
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
	if kind != "true":
		incoming = maxf(0.0, b.pdr) if physical else (maxf(0.0, b.mdr) if magical else 1.0)
	var pierce: float = frame.physicalIncomingPierce if physical else frame.magicalIncomingPierce
	if incoming > 0.0 and incoming < 1.0:
		incoming = 1.0 - (1.0 - incoming) * (1.0 - clampf(pierce, 0.0, 1.0))
	incoming *= maxf(0.0, frame.incomingMultiplier)
	var guard := 1.0 if kind == "true" else (1.0 / (2.0 * b.grd) if b.is_guard() else 1.0)
	var growth := maxf(0.0, frame.growthMultiplier) * XZhenqi.damage_mult(a, b, options)
	var tianqi := XTianqiCombat.damage_mult(a, b) if ctx_tq else 1.0  # 天启篇档位出伤／承伤、弱者协力、助力位光环（独立乘区，只乘一次；原版档恒 1）
	if ctx_tq and dmg_type in [1, 5]:
		tianqi *= XTianqiBrand.taken_mult(b)  # 天启篇烙印发作「破防」：这一回合和下一回合受到的生命伤害 ×1.3（只生命伤害、吸取；开关关着恒 1）
	var tq_elem := tq_deck and b is XEnemy
	var conv_e := 0 if (explicit != null or frame.noElement) else conversion_id(item, a, options)
	var orig_list := originals if not originals.is_empty() else ([] if explicit != null or frame.noElement else original_elements(item, a, options))
	# 多属性取最有利的一个候选（installDamageElementRuntime）。<Multi-Element Rule: …> 被它接管，原版改五种规则数值都不变（multi_element_probe）。
	var best := {}
	var cands := []
	var hp_type := int(item.get("damage", {}).get("type", 0)) in [1, 5]  # 去全队 ×6 只动 HP 伤害、HP 吸取（XTianqiNoX6）
	var deck_phys: bool = not eff_no_element and not xmas_assim and explicit == null and deck_physical(item, a, not originals.is_empty(), options)  # T449：DECK 下原物理招的无属性候选读物理增伤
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
					resistance = float(er.rate)
					tq_kind = str(er.kind)
				else:
					var raw_res := XBattler.element_rate_in(b, e, ctx_save)
					resistance = (1.0 if XGuardianRework.neutral(b) else XGuardianRework.resistance(b, raw_res)) if ctx_tq else raw_res  # 守层者一刀切抗性折进血量（O-402 ELEM）
					absorb = resistance < 0.0
					resistance = apply_resistance_pierce(resistance, frame, e)
					if not absorb and resistance > 0.0:
						resistance *= XXmasGearBattle.incoming_element_mult(b, e, options)  # T801 雪绒护手：受到寒冰(3)伤害降低（西游档、非吸收）
			var match_rate: float = 1.0 if kind == "true" or tq_elem else matchup(e, affinity(b), ctx_save, true)
			var bonus: float = 1.0 if eff_no_element or (not originals.is_empty() and oe <= 0) else _module_element_bonus(a, oe, frame)
			var flat_element := 0.0 if eff_no_element or (not originals.is_empty() and oe <= 0) else _sum_yep(a, "elementAmplifyN", oe, _yep_objects(a))
			var multiplied: float = (basis + flat_element * mastery_rate * float(frame.skillMultiplier)) * normal_mult * bonus * race.multiplier * final_mult * (1.0 if absorb else growth)
			var crit: float = 1.0 if absorb else critical_mult
			var before_fixed: float = multiplied * defense * match_rate * absf(resistance) * incoming * crit
			var flat: float = 0.0 if kind == "true" else _flat_mitigation(a, b, e, frame) + race.flat
			if not absorb and hp_type:
				flat *= XTianqiNoX6.flat_unit(a, b)  # 去全队 ×6：HP 伤害、吸取的固定减伤在确认阶段之后扣，跟着缩 1/6 才和原来等价（O-470）；MP 照旧 ×6、不缩
			var independent: float = 1.0 if absorb else _independent(a, item, oe, frame, cached_self_rates, ctx_tq)
			var gross: float = 0.0 if resistance == 0.0 else maxf(0.0, before_fixed) * independent * guard * tianqi
			# 固定减伤（harmRe、种族减免）在 Confirm 之后、React 之前扣（apply_fixed_mitigation），这里只算扣之前的；吸收时照原版先扣
			var value: float = -maxf(0.0, before_fixed - flat) * guard * (XTianqiNoX6.heal_scale(b) if hp_type else 1.0) if absorb else gross  # 天启篇：敌人被元素吸收的 HP 回血跟血量同缩（MP 不缩）
			cands.append({"gross": value, "flat": flat, "resistance": resistance})
			var row := {"element": e, "bonus": bonus, "defense": defense, "matchup": match_rate, "resistance": resistance, "tianqiKind": tq_kind,
				"incoming": incoming, "terminal": final_mult, "normal": normal_mult, "race": race.multiplier, "growth": 1.0 if absorb else growth,
				"critical": crit, "independent": independent, "guard": guard, "fixedMitigation": flat, "beforeFixed": gross, "value": value}
			if ctx_tq and XTianqiLedger.detail_on():  # 伤害加成总账：五池明细（只加明细，天启篇档才有）
				var em := float(frame.elementMultiplier.get(str(oe), 1.0))
				row.merge(XTianqiLedger.pools(frame, oe, bonus / em if em != 0.0 else 0.0, normal_mult, crit, tianqi, race.multiplier, independent))
				if XTianqiBase.on():  # 期四「天启注视」单列一行：只记 K 本身（已含在 tier 那一格的 damage_mult 里，不再乘）
					row["gaze"] = {"name": XTianqiBase.GAZE_NAME, "k": XTianqiBase.k_base(), "desc": XTianqiBase.GAZE_DESC}
			if best.is_empty() or value > best.value:
				best = row
	if ctx_tq and XTianqiLedger.auditing(a):  # 伤害加成总账守卫：单独相乘的口子都要能认出来源（只记、不改数）
		var self_rates := _self_rates(a, ctx_tq)
		XTianqiLedger.audit(item, a, report.trace, facts, {"skill_pass": maxf(0.0, 1.0 + pass_rate), "race": race.multiplier, "independent": float(self_rates[0]) * float(self_rates[1])})
	var settled: float = best.value
	if options.get("variance", true) and not options.get("preview", false):
		settled = apply_variance(settled, int(item.damage.variance), options.get("random"))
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


## 同 preview_hit，另给暴击倍率 criticalIf（暴击时 calculate 乘的那一项；伤害技没有 breakdown 时 1）和元素判定 tianqiKind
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
	var out := {"value": v, "criticalIf": float(bd.get("criticalIf", 1.0)), "tianqiKind": str(bd.get("row", {}).get("tianqiKind", ""))}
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
	# 敌人出伤倍率（XEnemy.output_scale；守层者按楼层重算攻击用，默认 1 不动）：只乘对我方的 HP 伤害／吸取
	if a is XEnemy and out > 0.0 and int(item.damage.type) in [1, 5]:
		var k: float = a.skill_scale(item)  # T239（D248 C）：守层者集火招单独倍率，其余同 output_scale
		if k != 1.0:
			out = roundf(out * k)
	if a is XEnemy and b is XEnemy and out > 0.0 and int(item.damage.type) in [1, 5] and XTianqiNoX6.heal_scale(b) != 1.0:
		out = maxf(1.0, roundf(out * XTianqiNoX6.heal_scale(b)))  # 去全队 ×6：敌人打敌人（混乱、魔法反射）不带 ×6，敌人血量缩了也跟着缩（O-470）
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
	var es := original_elements(item, a)  # v0.62：治疗只转换 HP 伤害，不看转换后的属性增伤
	var mult := 1.0
	if not es.is_empty():
		mult = 0.0
		for e in es:
			mult += _module_element_bonus(a, e, frame)
		mult /= es.size()
	var value: float = base * mult * maxf(0.0, frame.healingMultiplier) * maxf(0.0, b.rec)
	var eh := XTianqiNoX6.enemy_heal(item, a, b)  # 天启篇：敌人给敌人的绝对值回复跟血量同缩（O-470／O-469）
	if eh != 1.0:
		# T243 R1 P1-1：期四把公式固定底数换成了 b 生命上限的百分比（已含 1/6、守层者 k），这一截不再乘；只缩原公式剩下的属性项（如 a.mat×1000）
		var part := minf(XTianqiBase.skill_abs_part(item, a, b), absf(base))
		if part > 0.0:
			var abs_v := -part if base < 0.0 else part
			value = (value - abs_v * mult * maxf(0.0, frame.healingMultiplier) * maxf(0.0, b.rec)) * eh + abs_v * mult * maxf(0.0, frame.healingMultiplier) * maxf(0.0, b.rec)
		else:
			value *= eh
	# installDamageElementRuntime.healing：治疗被动在浮动与取整之前相乘。
	if value < 0.0 and a is XActor and not XGuyu.skip_heal_rate(item, a):  # 谷雨 applyPassiveHealRate 包装：泽苍生已算过
		for bonus in a.passive_values("passiveHEUP"):
			value *= 1.0 + float(bonus) * 0.01
	if options.get("variance", true) and not options.get("preview", false):
		value = apply_variance(value, int(item.damage.variance), options.get("random"))
	return {"value": XPower.js_round(minf(0.0, value)), "settled": value, "critical": false, "breakdown": {"base": base, "elementMultiplier": mult}}  # Math.round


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
	var base := eval_formula(item, a, b, vars)
	var vals := []
	for pid in [2, 4]:
		var proxy := _ParamProxy.new(a, pid)
		vals.append(maxf(0.0, eval_formula(item, proxy, b, vars) - base))
	var s: float = vals[0] + vals[1]
	return [vals[0] / s, vals[1] / s] if s > 0.0 else [0.5, 0.5]


static func _race_factors(a: XBattler, b: XBattler) -> Dictionary:
	var boost := 0.0
	var flat: float = 0.0
	var target_ids: Array = b.race_ids() if not b.is_actor() else []
	var source_ids: Array = a.race_ids() if not a.is_actor() else []
	var fast := SELF_RATE_FAST and not XTianqi.active(XState.current)
	if not fast or not target_ids.is_empty():
		for o in objects(a):
			var note := str(o.get("note", ""))
			if fast and note.findn("EnemyRaceBo") < 0:
				continue
			for m in XActor._scan(note, "(?i)<EnemyRaceBo(\\d+)\\s*:\\s*([+-]?[\\d.]+)%?\\s*>"):
				if target_ids.has(int(m[0])):
					boost += float(m[1]) / 100.0
	if not fast or not source_ids.is_empty():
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


static func _flat_mitigation(a: XBattler, b: XBattler, e: int, frame: Dictionary) -> float:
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
