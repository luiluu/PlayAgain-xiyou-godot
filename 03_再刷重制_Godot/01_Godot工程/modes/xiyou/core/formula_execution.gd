class_name XFormulaExecution
extends XFormulaProgram
## The only privileged formula entry. Preview uses private battler copies and no real stream.
## Bounded debug diagnostics contain values only, never live battler references.
static var diagnostics: Array = []
## T813：status＝pure 的公式（读不写：没有 gain／addShield 等作用）求值时开 XActor 只读窗口（O-348 同一套，窗口里有写入照样当场作废），
## 一条公式里读的几项能力值共用同一份技能表、特性表，不再每读一项各开各关重算一遍。效果型（effectful）公式不开。
## 回退：PURE_READ_WINDOW = false（每读一项能力值各开各关窗口，同原来）。
static var PURE_READ_WINDOW := true
const DIAGNOSTIC_LIMIT := 128

static func _unavailable(item: Dictionary, execute: bool, reason: String) -> Dictionary:
	return _report(item, execute, {"available": false, "value": 0.0, "diagnostic": reason, "effectJournal": [], "results": {}})

static func _report(item: Dictionary, execute: bool, out: Dictionary) -> Dictionary:
	if execute and not out.available:
		var row := {"kind": str(item.get("kind", "skill")), "id": int(item.get("id", 0)), "diagnostic": str(out.diagnostic)}
		diagnostics.append(row)
		if diagnostics.size() > DIAGNOSTIC_LIMIT:
			diagnostics.pop_front()
		push_warning("[xiyou] formula unavailable: " + JSON.stringify(row))
	return out

var _battlers := {}
var _skill_id := 0
var _hits := false  # 这条公式算的是打出去的 HP 伤害（类型 1、5），不是回复
var resources: XResourceContext
var _random: XRandomStream

## evalDamageFormula 的异化包装（逆骨）：公式求值期间压公式帧
## want_after（T813）：false＝不拍结果里的 after（双方事后快照）；战斗结算 XBattleLogic._formula_raw 只读 value／diagnostic，不要它
static func run_item(item: Dictionary, a: XBattler, b: XBattler, variables, switches := {}, execute := false, random: XRandomStream = null, resource_context: XResourceContext = null, want_after := true) -> Dictionary:
	var guyu = XGuyu.formula(item, a, b, true)  # 谷雨 evalDamageFormula 包装（异化之外）：治疗按最大生命比例、绽放与终结按威力
	if guyu != null:
		return {"available": true, "value": float(guyu), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	var line = XTianqiEnemyLine.formula(item, a, b, execute, resource_context)  # T993：启封敌人改招（没改写为 null）
	if line != null:
		return {"available": true, "value": float(line), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	var old_view := XTianqiEnemyLine.heal_view(item, a, b)
	if old_view:
		XTianqiEnemyLine.legacy_view = true
	XAlienBattle.push_formula(item, a, b, true)
	XHubris.push_formula(item, a, b)  # 狂妄 evalDamageFormula 包装：物理（类型 1／5）公式里目标物防打折
	var out := _run_item(item, a, b, variables, switches, execute, random, resource_context, want_after)
	XHubris.pop_formula()
	XAlienBattle.pop_formula()
	if old_view:
		XTianqiEnemyLine.legacy_view = false
	return out


static func _run_item(item: Dictionary, a: XBattler, b: XBattler, variables, switches := {}, execute := false, random: XRandomStream = null, resource_context: XResourceContext = null, want_after := true) -> Dictionary:
	var program: Dictionary = item.get("damage", {}).get("formulaProgram", {})
	var status := str(program.get("status", "unsupported"))
	if str(item.get("damage", {}).get("formula", "")).begins_with("CodexHeartsteel.damage("):  # 巨人吞噬 10227／10228（XHeartsteel.formula）
		return {"available": true, "value": XHeartsteel.formula(a, b), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if XTianqiSkills.attack1_applies(item, a):  # T553：天启篇我方 1 号普攻＝物攻 ×1 × 等级缩放（敌人照旧，ATTACK1 回退）
		return {"available": true, "value": XTianqiSkills.attack1_formula(a, b, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and program.get("module") == XTianqiSkills.MODULE:  # 天启篇全角色技能重构（XTianqiSkills.formula）
		var tq := XTianqiSkills.formula(a, b, item)
		if execute:
			XTianqiSkills.after_formula(a, b, item)  # 护盾（shield）只在正式结算时加，预估、AI 估值不加
		return {"available": true, "value": tq, "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and not XTianqiGeneralBooks.MODULE.is_empty() and program.get("module") == XTianqiGeneralBooks.MODULE:  # 天启篇通用书第一批（XTianqiGeneralBooks.formula）
		return {"available": true, "value": XTianqiGeneralBooks.formula(a, b, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and program.get("module") == "gojo":  # 天启篇五条悟虚式「茈」（XGojo.formula，按对数取系数）
		return {"available": true, "value": XGojo.formula(a, b, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and not XTianqiFukong.MODULE.is_empty() and program.get("module") == XTianqiFukong.MODULE:  # 天启篇芙空／咩咩子（T647，XTianqiFukong.formula）
		return {"available": true, "value": XTianqiFukong.formula(a, b, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and program.get("module") == "cat":  # 整条公式是 CodexCat.formula(user,item,b)（转换器 MODULE_FORMULAS）
		return {"available": true, "value": XCat.formula(a, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and program.get("module") == "garou":  # CodexGarou.base(a,b,id)（173 饿狼，XGarou.formula）
		return {"available": true, "value": XGarou.formula(a, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and program.get("module") == "mira":  # CodexMira.damage(a,b,id)（168 米拉，XMira.formula）
		return {"available": true, "value": XMira.formula(a, b, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and program.get("module") == "sukuna":  # CodexSukuna.damage(a,b,id,this)（172 宿傩，XSukuna.formula）
		return {"available": true, "value": XSukuna.formula(a, b, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and program.get("module") == "toji":  # CodexToji.damage(a,b,id,this)（171 甚尔，XToji.formula）
		return {"available": true, "value": XToji.formula(a, b, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and program.get("module") == "jingliu":  # CodexJingliu.damage(a,b,id)（170 镜流，XYomiJingliu.j_formula）
		return {"available": true, "value": XYomiJingliu.j_formula(a, b, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and program.get("module") == "yomi":  # CodexYomi.damage(a,b,id)（169 黄泉，XYomiJingliu.formula）
		return {"available": true, "value": XYomiJingliu.formula(a, b, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and program.get("module") == "liuying":  # CodexLiuying.damage(a,b,id)（179 流萤，XLiuying.formula）
		return {"available": true, "value": XLiuying.formula(a, b, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and program.get("module") == "canglong":  # 苍龙破晓重做五招（146，XCanglong.formula；O-314）
		return {"available": true, "value": XCanglong.formula(a, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and program.get("module") == "rimuru":  # 西游档利姆露重做六招（166，XRimuru.formula；T708）
		return {"available": true, "value": XRimuru.formula(a, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and program.get("module") == "yunshang":  # CodexYunshang.formula(this,a,b)（174 云裳，XYunshang.formula）
		return {"available": true, "value": XYunshang.formula(a, b, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and program.get("module") in ["tusu", "xuan"]:  # CodexTusu.damage／CodexXuan.damage、heal（176 屠苏、177 璇，XTusuXuan.formula）
		var tx = XTusuXuan.formula(a, b, item)
		if tx == null:
			return _unavailable(item, execute, "unsupported_program")
		var signed := maxf(0.0, float(tx)) * (-1.0 if int(item.get("damage", {}).get("type", 0)) in [3, 4] else 1.0)  # 同 XFormulaProgram：回复取负（回光 CodexXuan.heal）
		return {"available": true, "value": signed, "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if status == "module" and program.get("module") == "raven":  # 渡鸦 5 个伤害技能的整条公式（167，XRaven.formula）
		return {"available": true, "value": XRaven.formula(a, b, item), "diagnostic": "", "effectJournal": [], "results": {}, "executed": execute}
	if int(program.get("version", 0)) != 1 or not status in ["pure", "effectful"]:
		return _unavailable(item, execute, "unsupported_program")
	var mode: String = str(XDamage.elements_data().skills.get(str(int(item.id)), {}).get("mode", ""))
	if status == "effectful" and mode == "mixed":
		return _unavailable(item, execute, "effectful_mixed_pending")
	for battler in [a, b]:
		var reason := XResourceContext.supported(battler) if status == "effectful" else ""
		if not reason.is_empty():
			return _unavailable(item, execute, reason)
	var first: XBattler = a if execute else XFormulaContext.clone_battler(a)
	var second: XBattler = first if a == b else (b if execute else XFormulaContext.clone_battler(b))
	if first == null or second == null:
		return _unavailable(item, execute, "unregistered_snapshot_type")
	var vm := XFormulaExecution.new()
	vm._battlers = {"a": first, "b": second}
	vm._skill_id = int(item.id)
	vm._hits = int(item.damage.type) in [1, 5] and first != second
	vm._random = random if execute else null
	vm.resources = resource_context if execute and resource_context != null else XResourceContext.new()
	if not execute and resource_context != null:
		vm.resources.slots[first] = resource_context.result(a).duplicate(true)
		vm.resources.slots[second] = resource_context.result(b).duplicate(true)
	vm.resources.preview = not execute
	vm.resources.random = vm._random
	vm.resources.labels[first] = "a"
	if second != first:
		vm.resources.labels[second] = "b"
	var context := {"v": variables, "s": switches}
	var windowed := PURE_READ_WINDOW and status == "pure"
	if windowed:
		XActor.read_begin()  # T813：纯公式只读双方，整条公式共用一个只读窗口（物攻、魔攻、暴击不再各自重算技能表、特性表）
	var out := vm._run(program, context, int(item.damage.type), {})
	if windowed:
		XActor.read_end()
	out.effectJournal = vm.resources.journal
	out.results = {"a": vm.resources.result(first).duplicate(true), "b": vm.resources.result(second).duplicate(true)}
	if want_after:
		out.after = {"a": vm.resources.snapshot(first), "b": vm.resources.snapshot(second)}
	out.executed = execute
	if bool(out.get("available", true)):  # R1 P3-1：公式求值失败（不可用）的不换
		out.value = XTianqiBase.skill_formula(item, a, b, float(out.value))  # 天启篇期四（ABS_SKILL）：技能固定回复／吸取的底数换成对象上限的整数百分比（abs_rescale.json；关着、西游档原样）
	out.value = XImportedBalance.formula_value(float(out.value), a, item)  # Game_Action.evalDamageFormula 的导入效果平衡（÷10）
	return _report(item, execute, out)

func _row(receiver: String) -> Dictionary:
	var battler: XBattler = _battlers[receiver]
	return XFormulaContext.row(battler, _skill_id)

func _read(node: Dictionary):
	if node.name == "mastery" and _battlers[node.receiver].has_meta("formula_read_error"):
		_fail("formula_read_error")
		return UNDEFINED
	var b: XBattler = _battlers[node.receiver]
	var args: Array = node.args.map(func(arg): return _expr(arg))
	var index := _number(args[0]) if args.size() == 1 else NAN
	var valid := not is_nan(index) and not is_inf(index) and index == floorf(index)
	match str(node.name):
		"equipment_level":
			if not b is XActor:
				return _fail("equipment_query_requires_actor")
			return XEquipmentView.first_armor_level(b.equip_list(), int(index)) if valid else 0.0
		"element": return b.element_rate(int(index)) if valid else 1.0
		"mastery": return 0 if XTianqiSkills.mastery_on() else (b.skillMasteryLevel(int(index)) if valid else 0)  # 天启篇：熟练度不再乘进公式
		"has_state": return b.is_state_affected(int(index)) if valid else false
		"states_count": return b.states().size()
		"max_tp": return b.max_tp()
		"actor_id": return b.actor_id if b is XActor else null
		"hp_rate": return _divide(b.hp, b.mhp)
		"mp_rate": return _divide(b.mp, b.mmp) if b.mmp != 0.0 else 0.0
		"param": return b.param(int(index)) if valid and index >= 0 and index < 8 else UNDEFINED
		"xparam": return b.xparam(int(index)) if valid and index >= 0 and index < 10 else UNDEFINED
		"sparam": return b.sparam(int(index)) if valid and index >= 0 and index < 10 else UNDEFINED
	return _fail("unknown_read")

func _property(receiver: String, name: String):
	if _hits and receiver == "b" and name in ["hp", "mhp"]:
		return XTianqiOpeningFold.unfolded_life(_battlers.b, float(_battlers.b.get(name)))  # T996 返修2：按目标生命算的伤害照折血前的算
	return _battlers[receiver].get(name) if name in XFormulaContext.PROPERTIES.split(" ") else _fail("unknown_property")

func _gain(receiver: String, resource: String, amount: float):
	if not _error.is_empty():
		return UNDEFINED
	if resource == "hp" and amount < 0.0 and receiver == "b":  # T889（D511）：公式里顺手扣的固定数（净化之雷 3000）过一次抗性
		var pass_mult := XTianqiResist.mech_rate(XAlienBattle.active_logic(), _battlers.a, _battlers.b, "skill:%d" % _skill_id)
		var dir_mult := XTianqiNoX6.actor_direct_mult(_battlers.a, _battlers.b) if absf(amount) < 1e12 else 1.0  # T996：非即死固定扣血对齐敌人翻倍血量
		if pass_mult * dir_mult != 1.0:
			amount = -floorf(-amount * pass_mult * dir_mult)
	resources.gain(_battlers[receiver], resource, amount)
	if not resources.error.is_empty():
		return _fail(resources.error)
	return UNDEFINED

## ShieldSystem addShield：返回 undefined（公式通常写 x.addShield(...); 0）
func _add_shield(receiver: String, amount: float):
	if not _error.is_empty():
		return UNDEFINED
	resources.add_shield(_battlers[receiver], amount)
	return _fail(resources.error) if not resources.error.is_empty() else UNDEFINED

func _math(node: Dictionary):
	if node.name == "random" and _random != null:
		_draws += 1
		var value := _random.next_float("formula", str(_skill_id))
		return value if _random.error.is_empty() else _fail(_random.error)
	return super._math(node)
