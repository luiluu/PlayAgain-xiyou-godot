class_name XExtDot
extends RefCounted
## YEP_X_ExtDoT（持续伤害／再生）：回合结束 Game_Battler.regenerateAll 开头的 processDamageOverTimeStates。
## 状态备注 <DoT Formula: 式>／<Regen Formula: 式>／<Custom DoT／Regen Formula> 由转换器解析成状态记录的 `dot`
## （xiyou_export.parse_ext_dot）；这里按 dot_probe（oracle/dot.json）量到的原版次序执行：
## - 时机：持有者活着时，在 HP／MP／TP 再生（regenerateHp）与状态回合递减之前；每个带 dot 的状态按 states() 顺序各算一次
##   （名单在开头定下来：前一个状态把持有者打倒后，后面的仍然照算——倒下后挨扣、被再生拉起都发生）。
## - 数值：value = max(0, 式)，伤害取负、再生取正；波动 v = 随机(amp+1)+随机(amp+1)−amp（amp＝⌊|值|×波动%⌋，波动 0 不抽）；
##   元素非 0 再乘持有者对该元素的倍率；JS 的 Math.round（x+0.5 取整）；结果为 0 不动。
## - 公式里 a／origin＝状态施加者，b／user／target＝持有者；没有施加者记录（开战被动等）时 a＝持有者；记录存在但对象已不在＝公式报错，本状态本回合跳过。
## - 走资源上下文的 gainHp（护盾吸收、绑定、导入角色等都在那一层）；每次先清、后清结果槽，全部算完把原结果槽放回；
##   弹字与动画放进 regen 记录（hp＝结果槽 hpDamage，animation＝备注里的动画，没写按插件默认 59／46）。
## - 不做 maxSlipDamage（可以把持有者扣到 0，和 HP 再生率不同）；不播倒下（插件里 performCollapse 被注释掉），倒下由回合末结算统一演。
## 没做：（2038 的 Apply Effect 已由 state_effects 翻译，dot2）2038 的自定义再生公式里「施加者是角色」的分支（原版读全局泄漏的 value，实测起点 0＝什么也不做）；NaN 结果（原版把角色扣到 0，数据里没有）。
static var diagnostics: Array = []  ## 测试用：[{state, holder, reason}]
## 测试接缝（生产里为空）：context＝Callable(context, a, b, state_id) 改公式读到的能力值；element_rate＝Callable(b, element) -> float
static var test_hooks := {}


static func tick(logic: XBattleLogic, b: XBattler, logs: Array) -> void:
	XTianqiCombat.reset_dot_budget(b)  # T453：本回合持续伤害预算清账
	if not b.is_alive():
		return
	var rows := []
	for st in b.states():
		if st.has("dot"):
			rows.append(st)
	if rows.is_empty():
		return
	var resources: XResourceContext = logic._operation_resources(b)
	var saved := resources.result(b).duplicate(true)
	for st in rows:
		_one(logic, resources, b, st, logs)
	resources.seed_result(b, saved)
	logic._finish_lifecycle_operation(resources, b)


## 程序有没有读 a（状态施加者）：节点里 receiver 为 "a"。按程序摘要缓存。
static var _reads_origin_cache := {}
static func _reads_origin(program: Dictionary) -> bool:
	var key := str(program.get("source", {}).get("sha256", ""))
	if not _reads_origin_cache.has(key):
		_reads_origin_cache[key] = _mentions_a(program.get("steps", []))
	return _reads_origin_cache[key]


static func _mentions_a(node) -> bool:
	if node is Dictionary:
		if str(node.get("receiver", "")) == "a":
			return true
		for k in node:
			if _mentions_a(node[k]):
				return true
	elif node is Array:
		for child in node:
			if _mentions_a(child):
				return true
	return false


static func _diag(st: Dictionary, holder: XBattler, reason: String) -> void:
	diagnostics.append({"state": int(st.get("id", 0)), "holder": holder, "reason": reason})


static func _one(logic: XBattleLogic, rc: XResourceContext, b: XBattler, st: Dictionary, logs: Array) -> void:
	var d: Dictionary = st.dot
	var id := int(st.id)
	var kind := str(d.get("kind", ""))
	if kind == "unresolved":
		_diag(st, b, "dot_unresolved")
		return
	# 施加者：无记录＝持有者自己（stateOrigin 的兜底）；有记录但对象没了＝原版读属性报错，跳过
	var a: XBattler = b
	var origin_missing := false
	if b.state_origins.has(id):
		var w = b.state_origins[id]
		a = w.get_ref() if w is WeakRef else null
		origin_missing = a == null
		if origin_missing:
			a = b
	if origin_missing and (kind == "damagedot" or _reads_origin(d.get("program", {}))):
		_diag(st, b, "origin_missing")  # 原版：a 是 undefined，读属性报错，本状态跳过；公式不碰 a（常数）就照算
		return
	var value := 0.0
	# T944（D273）：这一跳里按持有者生命算出来的那一份占几成（0～1）；只对吃每回合 5% 预算的守层者／首领算，别人（小怪、我方、西游档）恒 0，不多算一次公式
	var life := 0.0
	var budgeted := not bool(d.get("healing", false)) and XTianqiCombat.boss_dot_budget(b) >= 0.0
	if kind == "tianqi":  # 天启篇技能重构的层数持续伤害（曹操霸道真气）
		value = XTianqiSkills.dot_value(a, b, d) * XTianqiSkillPeak.dot_mult(logic, b, id, bool(d.get("healing", false)))  # T884：施放时 10 级以上的那几级
		if not bool(d.get("healing", false)):
			value *= XTianqiResist.mech_rate(logic, a, b, "state:%d" % id) * XTianqiNoX6.actor_direct_mult(a, b)  # T889 过抗性；T996 去天启注视对齐敌人血量
	elif kind == "damagedot":
		# 2038：施加者是角色→原版取全局泄漏值，起点 0＝什么也不做；否则读持有者的 damagedot（Apply Effect 写入 state_data._damagedot，
		# 见 state_effects 2038 apply；敌人持有者 hasSkill 报错没写＝原版 value 是 undefined，gainHp(NaN) 对敌人什么也没改，只多一个 0 的弹字，这里不弹）
		if a is XActor or not b.state_data.has("_damagedot"):
			if not a is XActor:
				_diag(st, b, "damagedot_unset")
			return
		value = maxf(0.0, float(b.state_data._damagedot))
	else:
		var program: Dictionary = XTianqiBase.dot_program(id, d.program, b)  # 天启篇期四（T246）：公式里写死的底数先换成持有者生命上限的百分比，再算（max 0 照旧）
		var context := XFormulaContext.capture(a, b, logic.vars(), {}, 0, program)
		if test_hooks.has("context"):
			test_hooks.context.call(context, a, b, id)
		var out := XFormulaProgram.evaluate(program, context, 1)
		if not out.available or str(out.get("sourceValueKind", "finite")) != "finite":
			_diag(st, b, "formula_unavailable" if not out.available else "formula_" + str(out.sourceValueKind))
			return
		value = float(out.value)
		if budgeted:
			life = life_share(id, program, context, value, is_same(a, b))
		value = XTianqiBase.dot_value(id, value, b, program)  # 天启篇期四（总开关关着原样）：常数持续伤害整条换成持有者生命上限的百分比（abs_rescale.json，T081）
		if _reads_origin(program):
			value *= XTianqiSkillPeak.dot_mult(logic, b, id, bool(d.get("healing", false)))  # T884：只跟按施加者能力算的
		if not bool(d.get("healing", false)):
			value *= XTianqiResist.mech_rate(logic, a, b, "state:%d" % id)  # T889（D511）：公式读施加者面板的过一次抗性（下一行换成本层生命比例的整个改写，不受影响）
			if _reads_origin(program):  # T996：按施加者面板算的那一份对齐敌人血量；按持有者生命算的那一份跟着血条走，不乘
				var fold := _panel_fold(a, b, id, program, context, float(out.value))
				value *= fold[0]
				if budgeted:
					life = fold[1]
		value = XGuardianRework.dot_pct(id, value, a, b)  # T402（D257）：守层者本身挂的、表里单列的层（22 层三眼娃毒、出血）改按本层比例
	value = XTianqiTrumpet.dot_value(a, value)  # 天启篇号卷三号：自己上的持续伤害、持续回复 +33%
	var healing := bool(d.healing)
	if not healing and a is XActor and b is XEnemy:
		value *= XTianqiRunewords.dot_mult(a)  # T1010 P2-1：入殓师／致残之毒「持续伤害 +N%」作用于持续伤害每跳（仍受下方首领 5% 预算封顶）
	value = value if healing else -value
	var variance := int(d.get("variance", 20))
	if variance != 0:
		value = _variance(logic, value, variance)
	var element := int(d.get("element", 0))
	if element != 0:
		value *= float(test_hooks.element_rate.call(b, element)) if test_hooks.has("element_rate") else b.element_rate(element)
	value = floorf(value + 0.5)  # Math.round
	if healing and value > 0.0:
		value = XTianqiCombat.heal_amount(b, value, "regen_end", logic.state)  # T963：持续回复统一吃受疗（重伤归 0 不弹字）
	var _dot_used_before := XTianqiCombat.dot_budget_used(b) if logic.end_turn_audit else 0.0
	value = XTianqiCombat.cap_extdot(b, value, life)  # T453（D273）＋T944：守层者／首领身上按持有者生命算的那一份并进每回合 5% 预算，按施加者面板算的照常
	if logic.end_turn_audit and b is XEnemy:
		var _dot_spent := XTianqiCombat.dot_budget_used(b) - _dot_used_before
		if _dot_spent > 0.0:
			XTianqiHpAudit.note_extdot_budget_of(logic, b, id, _dot_spent)
	if value == 0.0:
		return
	rc.seed_result(b, XResourceContext.empty_result())
	rc.gain(b, "hp", value)
	var r := rc.result(b)
	var entry := {"type": "regen", "target": b, "hp": float(r.hpDamage), "state": id, "views": logic.views([b])}
	var animation := int(d.get("animation", 0))
	if animation > 0:
		entry["animation"] = animation
	logs.append(entry)
	rc.seed_result(b, XResourceContext.empty_result())


## T962 返修（P2-1）：a 给 b 挂上状态 id 以后，下一次回合末大约扣多少血（正数）。只读：不浮动、不记预算账；次序同 _one 的公式一支。
## 给自动战斗估状态价值用；只认按公式算的扣血（kind＝formula、非治疗），别的返回 0
static func expected_tick(logic: XBattleLogic, a: XBattler, b: XBattler, id: int) -> float:
	var d = XDB.rec("States", id).get("dot")
	if not d is Dictionary or str(d.get("kind", "")) != "formula" or bool(d.get("healing", false)):
		return 0.0
	var program: Dictionary = XTianqiBase.dot_program(id, d.program, b)
	var context := XFormulaContext.capture(a, b, logic.vars(), {}, 0, program)
	var out := XFormulaProgram.evaluate(program, context, 1)
	if not out.available or str(out.get("sourceValueKind", "finite")) != "finite":
		return 0.0
	var value := float(out.value)
	var budget := XTianqiCombat.boss_dot_budget(b)
	var life := life_share(id, program, context, value, is_same(a, b)) if budget >= 0.0 else 0.0
	value = XTianqiBase.dot_value(id, value, b, program)
	if _reads_origin(program):
		value *= XTianqiSkillPeak.dot_mult(logic, b, id, false)
	value *= XTianqiResist.mech_rate(logic, a, b, "state:%d" % id)
	if _reads_origin(program):
		var fold := _panel_fold(a, b, id, program, context, float(out.value))
		value *= fold[0]
		if budget >= 0.0:
			life = fold[1]
	value = XTianqiTrumpet.dot_value(a, XGuardianRework.dot_pct(id, value, a, b))
	if a is XActor and b is XEnemy:
		value *= XTianqiRunewords.dot_mult(a)
	var element := int(d.get("element", 0))
	if element != 0:
		value *= b.element_rate(element)
	if life > 0.0:
		value -= maxf(0.0, value * life - budget)
	return maxf(0.0, value)


## T996：[整条要乘的, 乘完以后按持有者生命算的那一份占几成]。只有施加者面板那一份吃 actor_direct_mult（猛击之伤：15% 生命不动，物攻×7 乘）
static func _panel_fold(a: XBattler, b: XBattler, id: int, program: Dictionary, context: Dictionary, raw: float) -> Array:
	var share := life_share(id, program, context, raw, is_same(a, b))
	var m := XTianqiNoX6.actor_direct_mult(a, b)
	if m == 1.0:
		return [1.0, share]
	var all := share + (1.0 - share) * m
	return [all, share / all if all > 0.0 else share]


## T944（D273）：一条持续伤害里「底数含持有者生命」的那一份占多少（0～1）。不点名状态号，从换算表和公式认：
## - abs_rescale.json 把常数整条换成持有者生命上限 × pct% 的（毒、出血、火海、怨毒等）：整条都是，返回 1；
## - 公式型：把程序里持有者的生命（b.hp／b.mhp／hp_rate；没有施加者记录或施加者就是自己时 a 的也算）和 dot_program 换上的生命底数
##   当成 0 再算一遍，少掉的那一份就是（猛击之伤 15% 生命＋物攻×7：只夹前一份；污染者 b.mhp×3%：整条）；
## - 施加者自己的生命（骨毒 487 的 a.mhp）、能力值、层数、常数都不算，返回 0。
## program：已经过 XTianqiBase.dot_program；context：算出 value 用的同一份上下文（不改它）；value：换算前的公式结果（正数）
static func life_share(id: int, program: Dictionary, context: Dictionary, value: float, self_origin: bool) -> float:
	var based := false
	var e := XTianqiBase.abs_entry("state_dot", id) if XTianqiBase.on() else {}
	if not e.is_empty() and str(e.new.get("mode", "")) != "raw" and str(e.new.get("pct_of", "mhp")) == "mhp":
		if not e.new.has("base"):
			return 1.0
		based = XTianqiBase.ABS_DOT_FORMULA and str(program.get("source", {}).get("sha256", "")) == str(e.new.get("sha256", ""))
	if value <= 0.0 or not (based or _reads_life(program, self_origin)):
		return 0.0
	var ctx := context.duplicate(true)
	for who in (["a", "b"] if self_origin else ["b"]):
		for name in ["hp", "mhp"]:
			if ctx[who].properties.has(name):
				ctx[who].properties[name] = 0.0
	var p := program
	if based:
		p = program.duplicate(true)
		var steps: Array = p.get("steps", [])
		var node = steps[0].get("value") if steps.size() == 1 and steps[0] is Dictionary else null
		while node is Dictionary and str(node.get("op", "")) == "binary":
			node = node.get("left")
		if node is Dictionary and str(node.get("op", "")) == "literal":  # 同 XTianqiBase.dot_program：最左边不是底数时那边也没换成生命，这里不动
			node["value"] = 0.0
	var out := XFormulaProgram.evaluate(p, ctx, 1)
	if not out.available or str(out.get("sourceValueKind", "finite")) != "finite":
		return 1.0  # 生命当 0 就算不出来（除以生命等）：整条按生命算，宁可夹住
	return clampf((value - float(out.value)) / value, 0.0, 1.0)


## 程序有没有读持有者的生命（self_origin：a 就是持有者）
static func _reads_life(node, self_origin: bool) -> bool:
	if node is Dictionary:
		if (str(node.get("receiver", "")) == "b" or (self_origin and str(node.get("receiver", "")) == "a")) and str(node.get("name", "")) in ["hp", "mhp", "hp_rate"]:
			return true
		for k in node:
			if _reads_life(node[k], self_origin):
				return true
	elif node is Array:
		for child in node:
			if _reads_life(child, self_origin):
				return true
	return false


## applyDamageOverTimeVariance：两次 Math.randomInt(amp+1) 相加再减 amp，符号随伤害方向
static func _variance(logic: XBattleLogic, damage: float, variance: int) -> float:
	var amp := floorf(maxf(absf(damage) * variance / 100.0, 0.0))
	var v := float(logic._mod(int(amp) + 1, "ext_dot_variance") + logic._mod(int(amp) + 1, "ext_dot_variance")) - amp
	return damage + v if damage >= 0.0 else damage - v
