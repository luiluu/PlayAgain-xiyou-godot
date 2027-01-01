class_name XStateEffects
extends RefCounted
## YEP/BSC phase dispatcher. KRZ cached lists and direct lifecycle slots share
## one execution path, including native-measured constant bonus steps.
## JS remains diagnostic-only. OTB action_end and unknown crit stay unfired.

const BATTLER_PHASES := ["battle", "turn_start", "turn_end", "regenerate", "action_start", "victory", "escape", "defeat"]
const ACTION_PHASES := ["initiate", "select", "deselect", "conclude", "confirm", "react", "respond", "establish"]
## 原来分散在 damage.gd 与 battle_logic.gd 的两个 op，统一在本类执行。
const SUPPORTED_OPS := ["mul", "user_param_damage", "hit_extra_pct", "value_steps", "value_program", "value_query", "gain_resource", "param_add",
	"poison_stack", "poison_tick", "add_state", "gain_steps", "set_variable", "syntax_error", "counter_init", "counter_set",
	"reserve_common_event", "noop", "revive", "effect_program", "costume_image", "costume_restore", "costume_form_remove"]
## 冻结版不触发的 phase：数据里有块但运行时从不调用
const NEVER_FIRED := {"action_end": "OTB 行动结束绕过 YEP_BuffsStatesCore 的 endAction 包装", "crit": "冻结版没有触发 crit 的插件"}
const DIAGNOSTIC_LIMIT := 500
const JS_TYPE_ERROR := "js_type_error"

## 测试观察者：每次某状态在某 phase 被分发时调用 (phase, state_id, holder, ctx)；ctx 是该状态这次调用的完整上下文
static var observer := Callable()
## 正在执行的上下文栈：每个状态每次调用压一层、返回后弹出（嵌套分发时外层上下文原样恢复，不用静态 acting 代替 user／origin）
static var _stack: Array = []
## 未翻译清单：{phase, state, holder, op}，同键只记一次
static var diagnostics: Array = []
static var _seen := {}
## $gameTemp.reserveCommonEvent 的编号（只存整数），由战斗逻辑在分发后 take_reserves 交给 XBattleCommonEvent.reserve
static var _reserves: Array[int] = []
## T943：预约时是谁的手（编号 → 弱引用），公共事件挂到敌人身上的状态算他的
static var _reserve_hands := {}
## fix1：原版笔误的修正，默认开，设 false 回原版
## 优化 O-155：不灭之躯 2554 RemoveState 笔误，复活不消耗状态
static var FIX_UNDYING_2554 := true
## 优化 O-156：护体罡气 2562 MP 归零时移除的是 1662 不是自己
static var FIX_QI_GUARD_2562 := true
## 优化 O-157：永世乐土 1302 说明写每个队友减伤 4%（最高 13%），原版累进一个没人读的字段
static var FIX_ELYSIA_GUARD_1302 := true
## 优化 O-158：剑道争锋 2575 叠层增伤，原版累进一个没人读的字段
static var FIX_SWORD_2575 := true
## 优化 O-159：挨打反击 1072 isDamageAffected 不存在，永远不反击
static var FIX_SCALE_COUNTER_1072 := true
## 优化 O-160：金剪追加 1068 crit 阶段冻结版不触发，暴击不追加
static var FIX_SCISSORS_CRIT_1068 := true
## 优化 O-161：往世乐土 1301 说明写不会死亡并放一株莲，原版倒下后强制行动放不出来
static var FIX_ELYSIUM_1301 := true
## 优化 O-162：秩序 1711、同谐 1716 else if 从小到大写，人多的分支永远到不了
static var FIX_ORDER_TIERS := true
## 优化 O-163：戮仙印记 1067 加成写在不生效的 Custom Damage Formula 里
static var FIX_MARK_5576 := true
## 优化 O-164：鼬被动 1318 !v == 1 写法，改成本意 v != 1
static var FIX_ITACHI_1318 := true
## 优化 O-165：绯红之夜 1683 变量号超范围写不进，永远不触发
static var FIX_CRIMSON_1683 := true
## BattleManager.queueForceAction 的 339 参数，由战斗逻辑在事件阶段取走（take_forces）
static var _forces: Array = []
## fix2：审查 38 P2-1。开战时清掉上一场残留的强制行动与公共事件预约队列（原版 $gameTemp 跨战斗不清，残留会在下一场执行）
static var FIX_QUEUE_CLEAR := true
## fix2：审查 38 P2-1。一次事件检查里追加的强制行动跑到队列空（原版整队列当一个公共事件跑，跑的过程中排进来的紧接着下一轮跑，不等下次检查）
static var FIX_FORCE_DRAIN := true
## 战斗双方（friendsUnit 用），XBattleLogic 开战时设
static var battle_units := {}
## YEP_X_CriticalControl 的 $gameSystem._forceCritical（必爆 541、755）；force_previous 是 Game_Action._prevForcedCriticalHit，每次 apply 清
static var force_critical := false
static var force_previous = null
## fix2 审查 38 P3-7：必爆 541、755 同时挂着时，原版 previous 被第二个状态盖成 true，整场强制暴击。按层数记，全部解除才回到最初值
static var FIX_FORCE_CRIT_STACK := true
static var force_depth := 0
static var force_base := false
## fix2：护体罡气 2562 说明写 9.9% 伤害由蓝代替，原版代码 1%（需要 FIX_QI_GUARD_2562 开着）
static var FIX_QI_RATE_2562 := true
## fix2：剑道争锋 2575 说明写用剑时伤害 +3.5%，fix1 按层数 0.5%×层、不限武器（需要 FIX_SWORD_2575 开着）
static var FIX_SWORD_RATE_2575 := true
## fix2 琼霄平衡（Kyo 授权 cc 调）：追加（金剪 1068）和反击（1072）打出的 5576／5577 不再触发追加和反击，防连锁
static var FIX_CHAIN_GUARD := true
## fix2 琼霄平衡：挨打反击 1072 每名持有者每回合最多反击 1 次（多个敌人同时打时不会连出多招）
static var FIX_COUNTER_ONCE := true
## 戮仙印记 1067 的倍率（备注写放大 400%，Kyo 定保持 ×4）
static var MARK_FACTOR := 4.0
static var chain_depth := 0
static var battle_turn := 0
static var _counter_turn := {}
const COUNTER_1072_RATE := 0.5  # 1072 脚本里写的几率
const CE_WUJI_COUNTER := 1599  # 张无忌挨打计数，满 4 次还手
const CHAIN_SKILLS := [5576, 5577]
## fix2：万古青天一株莲 7303 说明写回复所有队友（包括死亡），技能 scope 8 只打活的
static var FIX_LOTUS_7303 := true
## O-180（rules10）：一株莲 7303 说明「对敌方全体造成伤害」没写数值，原版只回复。定为对敌方全体造成本次回复总量 50% 的伤害
## （属性同技能 6，乘各自属性有效度，不暴击）；关回原版只回复
static var LOTUS_DAMAGE_7303 := true
const LOTUS_DAMAGE_RATE := 0.5
## O-179（rules10）：数据错误:暴击 1749 原版调 user.criticalRate()（不存在）报错无效果。按说明：持有者每 1% 最终暴击率，暴击时伤害 +1%
static var FIX_CRIT_1749 := true
## O-597（T205 R1）：半步真仙效果 1666 挂在攻击方身上（1665 每回合开始、2566 开战 user.addState），确认阶段原版写 target.removeState(1666)，
## target 是被打的人，持有者身上的删不掉，整回合每击都另扣一次（＝×2）；修成从持有者自删（只吃一下）。false＝原版
static var FIX_HALFSTEP_1666 := true
const HALFSTEP_STATE := 1666
## T491：西游档逐行移植曹操霸道真气（State 106）Regenerate 与天虎令气伤（State 1341）Apply／React（原版 v0.62.12，
## 法宝等级走 T490 共用读口 XEquipmentView.first_armor_level -> XMagicWeapon.combat_level，99 级等价 888）。
## 仅西游档（XState.current != null 且 not XTianqi.active(XState.current)）生效，天启篇零改动；false＝回退到未移植现状。
static var PORT_CAOCAO_TIANHU := true
const CAOCAO_STATE := 106
const CAOCAO_ARMOR := 3640
const TIANHU_STATE := 1341
const TIANHU_ARMOR := 3550
const TIANHU_SKILL := 7485
## T714（Kyo 12-05 事项 136）：西游档智识护符（4975→状态 1450 智识1）追加段保留主击结果槽，
## 单独记录过盾数字进 r.extra／r.record_hp／r.combo_hp，主击暴击弹字、宿傩看破追斩与数值不变；
## 仅西游档生效，天启篇与无存档静态参照零改动；false＝回退到原版通用 effect_program。
static var FIX_ERUDITION_1450 := true
const ERUDITION_STATE := 1450
## T714（Kyo 12-05 事项 136）：西游档神秘的构史（4977→状态 1446／1448 诡秘）确认阶段降伤修正：
## 1444 保留 ×0.5；1446 暴击时该次 HP 伤害 ×1/3、1448 正 HP 伤害 ×1/3（floor），不再转负回血，
## 吸收与治疗不受影响，并同步西游档护符 4977 说明行；false＝回退原版。
static var FIX_MYSTERY_1446_1448 := true
const MYSTERY_ARMOR := 4977
const MYSTERY_CRIT_DOWN_STATE := 1446
const MYSTERY_FINAL_DOWN_STATE := 1448
const MYSTERY_OLD_TEXT := "特效:诡秘(30%概率为我方全体附加 结算伤害*50% 爆伤结算*-300% 终伤结算*-300% 可能全都附加，也可能什么都没附加)"
const MYSTERY_NEW_TEXT := "特效:诡秘(以下效果各有30%概率为我方全体附加 结算伤害*50% 暴击时生命伤害*1/3 最终生命伤害*1/3 可能全都附加，也可能什么都没附加)"


## Private value-only adapter: current signed phase input, without the damage
## entry's zero initial value, nonnegative clamp or healing sign conversion.
class PhaseValueProgram:
	extends XFormulaProgram
	var _battlers := {}
	var _random: XRandomStream
	var _last_random := 0.0
	var _tag := ""

	func run_phase(program: Dictionary, ctx: Dictionary, value: float, execute: bool, extra := {}) -> Dictionary:
		if program.get("version") != 1 or not (program.get("status") == "pure" or (program.get("status") == "effectful" and not effects.is_empty())):
			return {"available": false, "value": value}
		var a: XBattler = ctx.user if execute else XFormulaContext.clone_battler(ctx.user)
		var b: XBattler = a if ctx.user == ctx.target else (ctx.target if execute else XFormulaContext.clone_battler(ctx.target))
		if a == null or b == null:
			return {"available": false, "value": value}
		_battlers = {"a": a, "b": b}
		_battlers.merge(effects.get("battlers", {}), true)
		var variables = ctx.variables if ctx.has("variables") else (XState.current.variable_array() if XState.current else {})
		_context = {"v": variables, "s": ctx.get("switches", {})}
		_random = ctx.get("random") if execute else null
		_tag = "%s:%s" % [ctx.phase, ctx.state_id]
		for name in program.locals:
			_locals[str(name)] = UNDEFINED
		var item: Dictionary = ctx.get("item", {})
		_locals.merge({"value": value, "se_hp": int(item.get("damage", {}).get("type", 0)) in [1, 3, 5],
			"se_magic": int(item.get("hitType", 0)) == 2, "se_physical": int(item.get("hitType", 0)) == 1,
			"se_critical": bool(ctx.get("critical", false))}, true)
		_locals.merge(extra, true)
		for step in program.steps:
			_step(step)
			if not _error.is_empty():
				break
		return {"available": _error.is_empty(), "value": _number(_locals.value), "diagnostic": _error}

	func _expr(node: Dictionary):
		if node.get("op") == "phase_call":
			return _phase_call(node)
		var value = super._expr(node)
		# These measured blocks use Game_Variables.value(), whose missing value is 0.
		# Keep the general formula VM's raw v[index]/undefined behavior unchanged.
		if node.get("op") == "lookup" and node.get("pool") == "v" and value is StringName and value == UNDEFINED:
			return 0.0
		return value

	## 状态块 effect_program（rules4）：副作用只在 execute 时做，经行动资源上下文（结果槽、护盾、死亡结算）；预览只算 value。
	var effects := {}
	var _saved_results := {}

	func _step(n: Dictionary) -> void:
		if n.get("op") == "members_loop":
			for member in XStateEffects._alive_friends(_battlers[n.receiver]):
				if not _error.is_empty():
					break
				_battlers["t"] = member
				_step(n.body)
			return
		if n.get("op") != "loop":
			super._step(n)
			return
		var name := str(n.name)
		while _error.is_empty() and _number(_locals[name]) <= _number(_expr(n.limit)):
			_step(n.body)
			_locals[name] = _number(_locals[name]) + 1.0

	func _gain(receiver: String, resource: String, amount: float):
		if effects.get("execute", false):
			if resource == "hp":
				var pctx: Dictionary = effects.get("context", {})
				if amount < 0.0:  # T889（D511）：脚本里按面板、固定数扣的血过一次抗性（附骨之疽 260、符文手套 50 等，名单在 damage_kinds.json）
					var src = pctx.get("origin") if pctx.get("origin") != null else pctx.get("user")
					var pass_mult := XTianqiResist.mech_rate(XAlienBattle.active_logic(), src, _battlers[receiver], "state:%d" % int(pctx.get("state_id", 0)))
					if pass_mult != 1.0:
						amount = -floorf(-amount * pass_mult)
				if amount < 0.0 and effects.get("dot", false):
					amount *= XTianqiSkillPeak.dot_mult(XAlienBattle.active_logic(), _battlers[receiver], int(effects.context.get("state_id", 0)))  # T884：毒奶这类每回合掉血的脚本，施放时 10 级以上的那几级（没到级恒 1）
					var dot_src = pctx.get("origin") if pctx.get("origin") != null else pctx.get("user")
					if dot_src is XActor and _battlers[receiver] is XEnemy:
						amount *= XTianqiRunewords.dot_mult(dot_src)  # T1010 P2-1：入殓师／致残之毒持续伤害数段
				amount = XTianqiNoX6.program_hp(pctx, _battlers[receiver], amount)  # 天启篇去全队 ×6：状态脚本里按绝对值写的扣血／回血（O-470）
				amount = XTianqiRelicFx.core_cost(int(pctx.get("state_id", 0)), pctx.get("user"), _battlers[receiver], amount)  # T1028 水晶花
				amount = XTianqiSkills.state_cost(int(pctx.get("state_id", 0)), _battlers[receiver], amount)  # T908：代价扣血最低留几点（没写的状态、西游档原样）
				if amount < 0.0 and str(pctx.get("phase", "")) == "react":
					amount = -XTianqiHorsemen.extra_loss(XAlienBattle.active_logic(), _battlers[receiver], -amount)  # T1031：受击脚本反弹给骑士：生存战锁血、混子之盾累计
				XTianqiRelicFx.quiet_shield = amount < 0.0 and XTianqiRelicFx.self_cost(int(pctx.get("state_id", 0)), pctx.get("user"), _battlers[receiver])
			(effects.resources as XResourceContext).gain(_battlers[receiver], resource, amount)
			XTianqiRelicFx.quiet_shield = false
		return UNDEFINED

	func _phase_call(n: Dictionary):
		var b: XBattler = _battlers[n.receiver]
		var args: Array = n.args.map(func(a): return _expr(a))
		if not _error.is_empty():
			return UNDEFINED
		match str(n.name):
			"is_dead":
				return b.is_dead()
			"is_alive":
				return b.is_alive()
			"is_actor":
				return b is XActor
			"is_battle_member":
				return not b is XActor or XStateEffects.battle_units.get("actors", []).has(b)
			"alive_friends":
				return float(XStateEffects._alive_friends(b).size())
			"death_state_id":
				return 1.0
			"state_rate":
				return 1.0 if XAlienBattle.forced_state(b, int(_number(args[0]))) else b.traits_pi(XBattler.TRAIT_STATE_RATE, int(_number(args[0])))
			"state_resist":
				return b.traits_set(XBattler.TRAIT_STATE_RESIST).has(int(_number(args[0])))
			"troop_size":
				return float(XStateEffects.battle_units.get("enemies", []).size())
			"enemies_alive":
				return XStateEffects.battle_units.get("enemies", []).any(XStateEffects._counts_alive)
			"not_origin":
				return b != effects.context.origin
			"first_weapon_type":
				return float(b.first_weapon_type()) if b is XActor else 0.0
			"has_skill":
				if not b is XActor:
					return _fail(JS_TYPE_ERROR)  # 敌人没有 hasSkill：TypeError，eval 外层接住
				return b.skills().any(func(sk): return int(sk.id if sk is Dictionary else sk) == int(_number(args[0])))
		if n.name == "throw":
			return _fail(JS_TYPE_ERROR)  # target.RemoveState 原版没有这个方法：TypeError，eval 外层接住，前面做过的留着、value 照常返回
		if not effects.get("execute", false):
			return UNDEFINED
		var resources: XResourceContext = effects.resources
		match str(n.name):
			"popup":
				resources.start_damage_popup(b)
				XStateEffects._emit_result(b, resources, effects.context)
			"clear_result":
				resources.seed_result(b, XResourceContext.empty_result())
			"save_result":
				_saved_results[b] = resources.result(b).duplicate(true)  # JsonEx.makeDeepCopy(target._result)
			"restore_result":
				if _saved_results.has(b):
					resources.seed_result(b, _saved_results[b])  # target._result = result
			"remove_state":
				resources.remove_state(b, int(_number(args[0])))
			"set_variable":
				if XState.current != null and XStateEffects._variable_writable(int(_number(args[0]))):
					XState.current.set_variable(int(_number(args[0])), _number(args[1]))
					# 同一块里先写后读（1769／1776 的 setValue 后接 value(同号)）要读到新值：块开头拿的是快照
					var written: float = XState.current.variable(int(_number(args[0])))
					if _context.v is Array and int(_number(args[0])) < _context.v.size():
						_context.v[int(_number(args[0]))] = written
					elif _context.v is Dictionary:
						_context.v[int(_number(args[0]))] = written
			"add_state":
				XStateEffects._add_state(b, int(_number(args[0])), effects.context)
			"animation":
				XStateEffects._note_anim(int(_number(args[0])), b, effects.context)
			"reserve":
				XStateEffects._reserve(int(_number(args[0])), b)
			"gain_gold":
				if XState.current != null:
					XState.current.gain_gold(int(_number(args[0])))
			"set_tp":
				resources.set_resource(b, "tp", _number(args[0]))
			"add_param":
				b.add_param(int(_number(args[0])), _number(args[1]))
				resources.refresh(b)
			"force_critical_on":
				if XStateEffects.FIX_FORCE_CRIT_STACK:
					if XStateEffects.force_depth == 0:
						XStateEffects.force_base = XStateEffects.force_critical
					XStateEffects.force_depth += 1
				else:
					XStateEffects.force_previous = XStateEffects.force_critical
				XStateEffects.force_critical = true
			"force_critical_restore":
				if XStateEffects.FIX_FORCE_CRIT_STACK:
					if XStateEffects.force_depth > 0:
						XStateEffects.force_depth -= 1
						if XStateEffects.force_depth == 0:
							XStateEffects.force_critical = XStateEffects.force_base
				elif XStateEffects.force_previous != null:
					XStateEffects.force_critical = XStateEffects.force_previous
			"set_hp":
				resources.set_resource(b, "hp", _number(args[0]))
			"queue_counter":
				var foe: XBattler = effects.context.user
				var item = effects.context.get("item")
				if item is Dictionary and XYomiJingliu.no_counter(foe, item):
					return UNDEFINED  # T775（D342，Y1）：西游档黄泉 4 专属技命中不排入状态强制反击（也不消耗目标本回合 1072 次数）
				if _last_random >= COUNTER_1072_RATE * XTianqiHorsemen.counter_mult(XAlienBattle.active_logic(), b):
					return UNDEFINED  # T1031：识破、破产。入队、记次数之前拦，用脚本里已经掷过的那一次
				var already: bool = XStateEffects.FIX_COUNTER_ONCE and XStateEffects._counter_turn.get(b, -1) == XStateEffects.battle_turn
				if not already:
					XStateEffects._counter_turn[b] = XStateEffects.battle_turn
					XStateEffects.queue_force_quiet(b, int(_number(args[0])), XStateEffects._unit_of(foe).find(foe))
			"queue_force_quiet":
				XStateEffects.queue_force_quiet(b, int(_number(args[0])), int(_number(args[1])))
			"queue_force":
				XStateEffects.queue_force(b, int(_number(args[0])), int(_number(args[1])), resources)
			"set_counter":
				XStateEffects._set_counter(b, int(_number(args[0])), _number(args[1]))
			"set_counter_if_empty":  # user._stateCounter[s] = user._stateCounter[s] || x：没有或为 0 才写
				var kept: float = float(b.state_data.get("_stateCounter", {}).get(str(int(_number(args[0]))), 0.0))
				if kept == 0.0:
					XStateEffects._set_counter(b, int(_number(args[0])), _number(args[1]))
			"add_actor_counter_level":
				XStateEffects._add_actor_counter_level(int(_number(args[0])), int(_number(args[1])))
			"collapse":
				pass  # performCollapse 只放倒下动画和音效：战斗场景看到死亡状态自己播
			_:
				return _fail("unknown_phase_call")
		return UNDEFINED

	func _property(receiver: String, name: String):
		if effects.is_empty() and _tag.begins_with("confirm:") and name in ["hp", "mhp"]:
			return XTianqiOpeningFold.unfolded_life(_battlers[receiver], float(_battlers[receiver].get(name)))  # T996 返修2：只改伤害数的程序（雷道之威 2583 比双方生命）
		return _battlers[receiver].get(name) if name in XFormulaContext.PROPERTIES.split(" ") else _fail("unknown_property")

	func _read(node: Dictionary):
		var b: XBattler = _battlers[node.receiver]
		match str(node.name):
			"states_count": return b.states().size()
			"hp_rate": return _divide(b.hp, b.mhp)
			"element": return b.element_rate(int(_number(_expr(node.args[0]))))
			"has_state": return b.is_state_affected(int(_number(_expr(node.args[0]))))
		return _fail("unsupported_phase_read")

	func _math(node: Dictionary):
		if node.name == "random" and _random != null:
			_draws += 1
			var value := _random.next_float("state_effect", _tag)
			_last_random = value
			return value if _random.error.is_empty() else _fail(_random.error)
		return super._math(node)


## 确认阶段的状态行（难度被动等价 → 套装归池）。T900：预演在只读窗口里时同一个人只拼一次，窗口里有写入照样作废（同 O-348）。返回的数组只读
static func _confirm_rows(holder: XBattler, rows: Array, execute: bool) -> Array:
	if execute or not (holder is XActor and XActor.READ_MEMO and XActor._read_depth > 0):
		return _confirm_rows_now(holder, rows)
	var m: Dictionary = (holder as XActor)._read_memo()
	if m.has("cfr"):
		if XActor.READ_VERIFY:
			(holder as XActor)._read_verify("confirm_rows", m.cfr, _confirm_rows_now(holder, rows))
		return m.cfr
	var gen := XActor._read_gen
	var fresh := _confirm_rows_now(holder, rows)
	if gen == XActor._read_gen:
		m.cfr = fresh
	return fresh


static func _confirm_rows_now(holder: XBattler, rows: Array) -> Array:
	rows = XTianqiNoDiffPassive.confirm_rows(holder, rows)  # 天启篇：三个难度被动的结算伤害改读数值表，按原状态位置插入（O-421）
	return XTianqiLedger.suit_confirm_rows(holder, rows)  # 天启篇伤害加成总账期二：套装状态「结果 ×k」对敌人改进③，这一步不再乘


## 对持有者当前的状态（快照、按状态顺序）分发一个 phase。ctx：Action 版给 {"attacker", "defender", "item"}；Battler 版可空。
static func run(phase: String, holder: XBattler, ctx := {}) -> float:
	var value := float(ctx.get("value", 0.0))
	if holder == null:
		return value
	var execute := _execution_requested(holder, ctx)
	# processStateEval uses states directly; typestates owns all action/turn lists.
	var rows: Array = holder.states().duplicate() if phase in ["battle", "victory", "escape", "defeat"] else holder.effect_states(phase, execute).duplicate()
	if phase == "confirm":
		rows = _confirm_rows(holder, rows, execute)
		rows = XTianqiAttackLine.confirm_rows(rows)  # T863：千刃乱雨不随普攻多打的那几下触发
		rows = XTianqiLedger.live_confirm_rows(holder, rows)  # 期四 live 增伤（T185 样板、T187 铺开，POOL_LIVE）：归池或停用的那一步对敌人不再乘
		if XTianqiLedger.auditing(holder):
			XTianqiLedger.audit_confirm(holder, rows, ctx)  # 总账守卫：确认阶段乘逐个认来源（只记不改数）
	elif phase == "establish":
		rows = XTianqiAttackLine.confirm_rows(rows)  # T862×T863：状态 1642 改到 establish 结算，过滤跟着挂到这一步
	for st in rows:
		var next := ctx.duplicate()
		next.execute = execute
		next.value = value
		value = run_one(phase, holder, st, next)
	return value

## Lifecycle slots execute even after the state has left the current list.
static func run_one(phase: String, holder: XBattler, st: Dictionary, ctx := {}) -> float:
	var c := context_for(phase, holder, int(st.id), ctx)
	c.value = float(ctx.get("value", 0.0))
	var effects: Array = st.get("effects", []).filter(func(e): return str(e.get("phase", "")) == phase)
	if effects.is_empty():
		return c.value
	# A cloned actor has no persistent capability. Keep this invocation silent,
	# including observer/diagnostics, even when its caller forgot execute=false.
	if effects.any(func(e): return e.get("op") == "param_add") and c.user is XActor and not c.user.can_add_param():
		c.execute = false
	var execute := bool(c.execute)
	# Game_Battler.customEffectEval always shadows the enclosing action domain,
	# including non-Boss/missing origins. Only native react1341/2550 override Action.
	var resources: XResourceContext = c.get("resources")
	var owns_resources := execute and resources == null and effects.any(func(e): return e.get("op") in ["poison_tick", "gain_steps", "add_state", "effect_program"] or e.has("addState") or (_handles_caocao_tianhu(phase, int(st.id), str(e.get("op", ""))) and phase != "apply"))
	if owns_resources:
		resources = XResourceContext.new()
		resources.random = c.get("random")
		for key in ["variables", "switches", "party_members", "emit"]:
			if c.has(key):
				resources.lifecycle_inputs[key] = c[key]
		resources.seed_result(holder, holder.runtime_result)
		c.resources = resources
	var special_react := phase == "react" and int(st.id) in [1341, 2550]
	var origin_domain := execute and resources != null and (not phase in ACTION_PHASES or special_react)
	if origin_domain:
		var source: XBattler = holder if special_react and int(st.id) == 2550 else c.origin
		var victim: XBattler = (c.user if int(st.id) == 2550 else c.target) if special_react else holder
		resources.boss_output.enter_action(source, victim)
	_stack.push_back(c)
	var alien_frame := execute and XAlienBattle.status_battle()
	if alien_frame:
		XAlienBattle.push_action(c.origin, {})  # 异化 customEffectEval 包装：来源是状态来源的帧（逆祷阻断其中对敌人的扣血）
	if execute and observer.is_valid():
		observer.call(phase, int(st.id), holder, c)
	for raw in effects:
		var e: Dictionary = raw
		if e.has("fix") and fix_on(str(e.fix)):
			var program = e.fixed
			if e.has("fix2") and fix_on(str(e.fix2)):
				program = e.fixed2
			e = {"phase": e.phase, "op": "effect_program", "program": program}
		var op := str(e.get("op", ""))
		if op == "mul":
			if _active(e, c):
				c.value = _rounded(c.value * float(e.k), str(e.round))
		elif op == "value_steps":
			if phase == "confirm" and mystery_1446_1448_active() and int(st.id) in [MYSTERY_CRIT_DOWN_STATE, MYSTERY_FINAL_DOWN_STATE]:
				if _active({"cond": "positive", "hpOnly": true}, c) and (int(st.id) == MYSTERY_FINAL_DOWN_STATE or bool(c.get("critical", false))):
					c.value = floorf(c.value / 3.0)
			else:
				for group in e.groups:
					if not _active(group, c):
						continue
					for step in group.steps:
						if step.get("criticalOnly", false) and not c.get("critical", false):
							continue
						var amount := _rounded(c.value * float(step.k), str(step.round))
						c.value = c.value + amount if step.kind == "add" else amount
		elif op == "value_program":
			var out := PhaseValueProgram.new().run_phase(e.program, c, c.value, execute)
			if out.available:
				c.value = _keep_down(e, c, out.value)
			elif execute:
				_diagnose(phase, int(st.id), holder, "value_program_unavailable")
		elif op == "costume_image" and execute:
			_costume_image(e, int(st.id), holder)
		elif op == "costume_restore" and execute:
			_costume_restore(int(st.id), holder, e, c)
		elif op == "costume_form_remove" and execute:
			_costume_form_remove(e, int(st.id), holder)
		elif op == "effect_program":
			if phase == "establish" and int(st.id) == ERUDITION_STATE and erudition_1450_active():
				if execute:
					_erudition_establish_1450(c)
			else:
				c.value = _effect_program(e, phase, int(st.id), holder, c, execute)
		elif op == "value_query":
			# 护盾一族：HP 伤害>0 就破盾（先判，清零后 value 已是 0）；元素只决定这一击挡不挡
			var breaks: bool = e.get("remove_self", false) and _active({"cond": "positive", "hpOnly": true}, c)
			c.value = _keep_down(e, c, _query_value(e, c, execute))
			if breaks and execute:
				_break_shield(e, holder, int(st.id), c)
		elif op == "param_add" and execute:
			_add_params(e, c)
		elif op == "gain_resource" and execute:
			if resources == null:
				_diagnose(phase, int(st.id), holder, "resource_context_missing")
			else:
				resources.gain(c.user, str(e.resource), float(e.amount))
				if not resources.error.is_empty():
					_diagnose(phase, int(st.id), holder, resources.error)
		elif op == "poison_stack" and execute:
			# Apply：x = x || 0; x += n。Remove：x = 0。层数挂在持有者身上，所有叠毒状态共用
			holder.state_data["_stackingPoison"] = (_truthy_number(holder.state_data.get("_stackingPoison")) + float(e.n)) if e.mode == "add" else 0.0
		elif op == "poison_tick" and execute:
			_poison_tick(e, holder, c, c)
		elif op == "add_state" and execute:
			# 暴击后加状态（Establish）：只看这个目标的结果槽 critical；addState 的回合参数原版不认
			if not e.get("criticalOnly", false) or c.get("critical", false):
				_add_state(c.get(str(e.who)), int(e.id), c)
		elif op == "gain_steps" and execute:
			_gain_steps(e, holder, c, c)
		elif op == "reserve_common_event" and execute:
			_reserve(int(e.id), holder)
		elif op == "set_variable" and execute:
			var vid := int(e.id)
			if XState.current != null and _variable_writable(vid):
				XState.current.set_variable(vid, float(e.value))
		elif op == "counter_init" and execute:
			# 计数 = 计数 || $gameVariables.value(V)：已有的（移除后也留着）不改
			var counters: Dictionary = c.user.state_data.get("_stateCounter", {})
			if _truthy_number(counters.get(str(int(e.state)))) == 0.0:
				counters[str(int(e.state))] = XState.current.variable(int(e.variable)) if XState.current != null else 0.0
			c.user.state_data["_stateCounter"] = counters
		elif op == "counter_set" and execute:
			var out := PhaseValueProgram.new().run_phase(e.program, c, 0.0, true)
			if out.available:
				var counters: Dictionary = c.user.state_data.get("_stateCounter", {})
				counters[str(int(e.state))] = out.value
				c.user.state_data["_stateCounter"] = counters
			else:
				_diagnose(phase, int(st.id), holder, "counter_set_unavailable")
		elif op == "revive":
			if execute:
				_revive(e, holder, int(st.id), c)
		elif op == "syntax_error":
			pass  # 原版这块解析失败（SyntaxError），customEffectEval 只报错，什么都不改
		elif op == "noop":
			pass  # 只写没人读的字段（user._bubbleWrapCooldown、_zuizhongshanghai、jqsbt）：冻结源 js 里没有任何地方读它们
		elif op == "user_param_damage" and execute and ctx.get("resources") != null:
			var r: Dictionary = ctx.record
			for p in e.params:
				var amount := float(c.user.get(str(p)))
				if amount > 0.0 and c.user is XEnemy and c.user.output_scale != 1.0:
					amount = maxf(1.0, roundf(amount * c.user.output_scale))  # 守层者重算（O-402）：轮回困难附加的「攻击＋魔攻」真伤也乘出伤倍率
				var pass_mult := XTianqiResist.mech_rate(XAlienBattle.active_logic(), c.user, c.target, "param:%s" % str(p))  # T889（D511⑥）：每段附加的攻击、魔攻各过各的抗性
				if pass_mult != 1.0:
					amount = floorf(amount * pass_mult)
				amount = XTianqiNoX6.scale_direct(c.user, c.target, amount)  # 去全队 ×6：按我方能力算的绝对值直接扣血跟敌人血量缩 1/6（O-470）
				if amount > 0.0:
					ctx.resources.gain(c.target, "hp", -amount)
					XNanoha.append_extra_popup(r, amount)
					r.record_hp = float(r.get("record_hp", 0.0)) + floorf(amount)
		elif op == "hit_extra_pct" and execute and ctx.get("resources") != null and XTianqiSkills.HIT_EXTRA_ON:
			var r2: Dictionary = ctx.record
			var base_dmg := float(r2.get("hp", 0.0))
			if base_dmg > 0.0 and c.target != c.user and int(c.item.get("damage", {}).get("type", 0)) in [1, 5]:
				var amount2 := floorf(base_dmg * float(e.pct + _hit_burst(e, c.target)) / 100.0)
				if amount2 > 0.0:
					ctx.resources.gain(c.target, "hp", -amount2)
					XNanoha.append_extra_popup(r2, amount2)
					r2.hit_extra = float(r2.get("hit_extra", 0.0)) + amount2
					r2.record_hp = float(r2.get("record_hp", 0.0)) + floorf(amount2)
		elif _handles_caocao_tianhu(phase, int(st.id), op):
			if execute:
				if int(st.id) == CAOCAO_STATE:
					_caocao_regenerate_106(holder, c)
				elif phase == "apply":
					_tianhu_apply_1341(holder)
				else:
					_tianhu_react_1341(c)
		elif not SUPPORTED_OPS.has(op):
			if ctx.has("untranslated"):
				ctx.untranslated.append({"state": int(st.id), "phase": phase})
			if execute:
				_diagnose(phase, int(st.id), holder, op)
	if alien_frame:
		XAlienBattle.pop_action()
	_stack.pop_back()
	if origin_domain:
		resources.boss_output.leave_action()
	if owns_resources:
		resources.publish()
	return c.value


## T862：同一目标身上按段计数，满 every 段清零并返回这一段多追加的百分比；计数挂在目标的 meta 上，敌人每场新建，不进存档
static func _hit_burst(e: Dictionary, target) -> int:
	if not e.has("every"):
		return 0
	var key := "tq_hit_burst_%d" % int(e.state)
	var n := int(target.get_meta(key, 0)) + 1
	target.set_meta(key, 0 if n >= int(e.every) else n)
	return int(e.burst) if n >= int(e.every) else 0


## 伤害 react／confirm 一族（rules4）：整块小程序。字段 target._xmx 等读进局部量、跑完写回；origin.属性块开头读好。
static func _effect_program(e: Dictionary, phase: String, _state_id: int, holder: XBattler, c: Dictionary, execute: bool) -> float:
	var vm := PhaseValueProgram.new()
	vm.effects = {"execute": execute, "resources": c.get("resources"), "context": c}
	vm.effects.battlers = {"o": c.origin}
	var regenerating: bool = phase == "regenerate" and execute
	vm.effects.dot = regenerating
	if regenerating:
		(c.resources as XResourceContext).seed_result(holder, XResourceContext.empty_result())  # regenerateStateEffects 每个状态先 clearResult
	var extra := {}
	var receivers := {"a": c.user, "b": c.target}
	for local in e.program.locals:
		var name := str(local)
		if name.begins_with("f_"):
			extra[name] = _field_read(receivers[name[2]], name.substr(4))
		elif name.begins_with("o_gearLevel_"):
			extra[name] = XEquipmentView.first_armor_level(c.origin.equip_list(), int(name.substr(12))) if c.origin is XActor else 0.0
		elif name.begins_with("o_elementRate_"):
			extra[name] = c.origin.element_rate(int(name.substr(14)))
		elif name.begins_with("o_"):
			extra[name] = float(c.origin.get(name.substr(2)))
			if name in ["o_hp", "o_mhp"]:
				extra[name] = XTianqiOpeningFold.unfolded_life(c.origin, extra[name])  # T996 返修2：吞云 566／577 等拿来源的生命当底数
		elif name == "se_state_id":
			extra[name] = float(_state_id)
		elif name == "se_attack":
			extra[name] = c.user.is_attack(c.get("item", {}))
		elif name == "se_item_id":
			var it = c.get("item")
			extra[name] = float(it.get("id", 0)) if it is Dictionary else 0.0  # this.item().id（2747，newsrc6）
		elif name == "se_can_crit":
			extra[name] = bool(c.get("item", {}).get("damage", {}).get("critical", false))
	var out := vm.run_phase(e.program, c, c.value, execute, extra)
	if regenerating:
		_emit_result(holder, c.resources, c)  # 块后外层 startDamagePopup，这才是目标掉血的弹字
		(c.resources as XResourceContext).seed_result(holder, XResourceContext.empty_result())
	if execute:
		for name in extra:
			if str(name).begins_with("f_"):
				_field_write(receivers[str(name)[2]], str(name).substr(4), vm._locals[name])
	if out.available or out.get("diagnostic") == JS_TYPE_ERROR:
		return out.value
	if execute:
		_diagnose(phase, _state_id, holder, "effect_program_unavailable")
	return c.value


static func _alive_friends(b: XBattler) -> Array:
	var unit: Array = battle_units.get("actors" if b is XActor else "enemies", [])
	return unit.filter(_counts_alive)


## Game_Battler.isAlive：isAppeared 且血不为 0；还没出现的隐藏敌人不算
static func _counts_alive(m: XBattler) -> bool:
	return m.is_alive() and not (m is XEnemy and (m as XEnemy).hidden)


## 回合、再生这些阶段没有命中记录：弹字走 ctx.emit 进战斗记录
static func _emit_result(b: XBattler, resources: XResourceContext, c: Dictionary) -> void:
	if c.get("emit") is Callable and c.emit.is_valid():
		var r := resources.result(b)
		c.emit.call({"type": "regen", "target": b, "hp": r.hpDamage if r.hpAffected else 0.0, "mp": r.mpDamage, "state": int(c.get("state_id", 0))})


static func _unit_of(b: XBattler) -> Array:
	return battle_units.get("actors" if b is XActor else "enemies", [])


## 修正版的强制行动：只排队，不像 queueForceAction 那样清所有结果（这一击的数字要留着）
static func queue_force_quiet(b: XBattler, skill: int, target_index: int) -> void:
	if FIX_CHAIN_GUARD and chain_depth > 0 and CHAIN_SKILLS.has(skill):
		return
	_forces.append([1 if b is XActor else 0, b.actor_id if b is XActor else _unit_of(b).find(b), skill, target_index])


## XDB 读 States 时调用：给 1666 确认阶段那段程序挂上 FIX_HALFSTEP_1666 的修正版（run_one 按开关选）
static func patch_states(t: Array) -> void:
	if HALFSTEP_STATE < t.size() and t[HALFSTEP_STATE] is Dictionary:
		for e in t[HALFSTEP_STATE].get("effects", []):
			fix_self_remove(e, HALFSTEP_STATE)


## 程序里有 remove_state(b, sid)（删被打的人身上的 sid）就挂 fix＝FIX_HALFSTEP_1666、fixed＝改成删 a（持有者）的副本；
## 总账 1666 的 as 换写（XTianqiLedger.live_confirm_rows）也走这里
static func fix_self_remove(e: Dictionary, sid: int) -> void:
	if str(e.get("op", "")) != "effect_program" or e.has("fix"):
		return
	var fixed: Dictionary = (e.program as Dictionary).duplicate(true)
	if _self_remove(fixed, sid):
		e.fix = "FIX_HALFSTEP_1666"
		e.fixed = fixed


static func _self_remove(node, sid: int) -> bool:
	var hit := false
	if node is Dictionary:
		if node.get("op") == "phase_call" and node.get("name") == "remove_state" and node.get("receiver") == "b" \
				and not (node.get("args", []) as Array).is_empty() and float(node.args[0].get("value", -1)) == float(sid):
			node.receiver = "a"
			hit = true
		for k in node:
			hit = _self_remove(node[k], sid) or hit
	elif node is Array:
		for x in node:
			hit = _self_remove(x, sid) or hit
	return hit


static func fix_on(name: String) -> bool:
	match name:
		"FIX_UNDYING_2554": return FIX_UNDYING_2554
		"FIX_QI_GUARD_2562": return FIX_QI_GUARD_2562
		"FIX_ELYSIA_GUARD_1302": return FIX_ELYSIA_GUARD_1302
		"FIX_SWORD_2575": return FIX_SWORD_2575
		"FIX_SCALE_COUNTER_1072": return FIX_SCALE_COUNTER_1072
		"FIX_ELYSIUM_1301": return FIX_ELYSIUM_1301
		"FIX_ORDER_TIERS": return FIX_ORDER_TIERS
		"FIX_ITACHI_1318": return FIX_ITACHI_1318
		"FIX_QI_RATE_2562": return FIX_QI_RATE_2562
		"FIX_SWORD_RATE_2575": return FIX_SWORD_RATE_2575
		"FIX_CRIT_1749": return FIX_CRIT_1749
		"FIX_HALFSTEP_1666": return FIX_HALFSTEP_1666
	return false


## 换装（setBattlerImage）：只有角色有；换装卡状态由 XCostumes 管，不走这里。_prevBattlerName 已有就不盖，所以同时两个时记的是最初的图。
static func _costume_image(e: Dictionary, state_id: int, holder: XBattler) -> void:
	if not holder is XActor or XCostumes.registry().has(state_id):
		return
	var a := holder as XActor
	if str(a.state_data.get("_prevBattlerName", "")) == "":
		a.state_data["_prevBattlerName"] = str(a.data().get("battlerName", ""))
	a.set_looks({"battlerName": str(e.image)})


## 敌人没有 setBattlerImage（TypeError，什么都不做）。没有记过旧图时原版把图设成 undefined 显示不出来，这里保留现状。
## addState（超蓝 2774，newsrc6）：没记旧图时退回角色本身的战斗图（user._prevBattlerName || user.actor().battlerName），还原后 addState(1)。
static func _costume_restore(state_id: int, holder: XBattler, e := {}, c := {}) -> void:
	if not holder is XActor or XCostumes.registry().has(state_id):
		return
	var a := holder as XActor
	var prev := str(a.state_data.get("_prevBattlerName", ""))
	if prev == "" and e.has("addState"):
		prev = str(XDB.rec("Actors", a.actor_id).get("battlerName", ""))
	if prev != "":
		a.set_looks({"battlerName": prev})
	a.state_data.erase("_prevBattlerName")
	if e.has("addState"):
		_add_state(a, int(e.addState), c)


## 超赛 2771～2773 移除（newsrc6）：移除效果在状态去掉之后跑。当前图还是自己那张（或空）才动：
## 剩下的形态里编号最大的接上；一个不剩就还原旧图（没记就用角色本身的图）并清掉记录。别的形态的图不碰。
static func _costume_form_remove(e: Dictionary, state_id: int, holder: XBattler) -> void:
	if not holder is XActor or XCostumes.registry().has(state_id):
		return
	var a := holder as XActor
	var forms: Dictionary = e.forms
	var current := str(a.data().get("battlerName", ""))
	if current != str(forms.get(str(int(e.own)), "")) and current != "":
		return
	var remaining: Array = forms.keys().map(func(k): return int(k)).filter(func(id): return a.is_state_affected(id))
	if not remaining.is_empty():
		a.set_looks({"battlerName": str(forms[str(remaining.max())])})
		return
	var prev := str(a.state_data.get("_prevBattlerName", ""))
	a.set_looks({"battlerName": prev if prev != "" else str(XDB.rec("Actors", a.actor_id).get("battlerName", ""))})
	a.state_data.erase("_prevBattlerName")


## BattleManager.queueForceAction：排进预约（$gameTemp.forceActionQueue，事件阶段跑 339，那时倒下了就不行动），并 clearResults 清所有战斗成员的结果槽。
static func queue_force(b: XBattler, skill: int, target_index: int, resources: XResourceContext) -> void:
	var unit: Array = battle_units.get("actors" if b is XActor else "enemies", [])
	_forces.append([1 if b is XActor else 0, b.actor_id if b is XActor else unit.find(b), skill, target_index])
	for side in ["actors", "enemies"]:
		for m in battle_units.get(side, []):
			resources.seed_result(m, XResourceContext.empty_result())


static func clear_queues() -> void:
	_forces.clear()
	_reserves.clear()
	_reserve_hands.clear()


static func has_pending_forces() -> bool:
	return not _forces.is_empty() or not _reserves.is_empty()


static func take_forces() -> Array:
	var out := _forces.duplicate()
	_forces.clear()
	return out


static func _set_counter(b: XBattler, state_id: int, value: float) -> void:
	var counters: Dictionary = b.state_data.get("_stateCounter", {})
	counters[str(state_id)] = value
	b.state_data["_stateCounter"] = counters


## $gameActors.actor(n)._stateCounter[s] += 等级。没计数时原版得 NaN，读的地方（paramState）当 0，这里不写 NaN（进存档会坏），留着没有。
static func _add_actor_counter_level(actor_id: int, state_id: int) -> void:
	if XState.current == null:
		return
	var a: XActor = XState.current.actor(actor_id)
	var counters: Dictionary = a.state_data.get("_stateCounter", {})
	if counters.has(str(state_id)):
		counters[str(state_id)] = float(counters[str(state_id)]) + float(a.level)


## _Shield、_xmx 只有这些块自己读写（不是护盾系统的护盾），记在 state_data；没写过时 undefined，回写时跳过。
static func _field_read(b: XBattler, field: String):
	return b.state_data.get("_" + field, XFormulaProgram.UNDEFINED)


static func _field_write(b: XBattler, field: String, value) -> void:
	if not value is StringName:
		b.state_data["_" + field] = value
	elif b.state_data.has("_" + field):
		b.state_data.erase("_" + field)  # 块里写了 = undefined（_reverenceMp）


## 自动复活一族（rules3，state_effects_probe revive.blocks）：Deselect 块的条件＋按原顺序的几步。
## 没 clearResult 的块（1164、1837）结果槽留着这次回血与状态变化；clearResult 的先弹字再清，这一击不显示、不算击杀（见 XBattleLogic.apply）。
static func _revive(e: Dictionary, holder: XBattler, state_id: int, c: Dictionary) -> void:
	var t: XBattler = c.target
	if not _revive_cond(e.cond, t, c):
		return
	var resources: XResourceContext = c.resources
	for step in e.steps:
		match str(step.do):
			"animation":
				_note_anim(int(step.id), holder, c)
			"remove_self":
				resources.remove_state(t, state_id)
			"remove_state":
				resources.remove_state(t, int(step.id))
			"add_state":
				if not step.has("need") or XTianqiSkills.owns(t, step.need):  # T848：改写表 revive.add_state 的 need（复活后带着这件专属物才挂）
					_add_state(t, int(step.id), c)
			"gain":
				resources.gain(t, str(step.resource), _revive_amount(step, t))
			"popup":
				resources.start_damage_popup(t)
			"clear_result":
				resources.seed_result(t, XResourceContext.empty_result())
			"add_variable":
				if XState.current != null and _variable_writable(int(step.id)):
					XState.current.set_variable(int(step.id), XState.current.variable(int(step.id)) + float(step.delta))


## 条件按原文短路：抽几次随机数与原版相同（down_each 真实倒下时最多抽两次）。
static func _revive_cond(cond: Dictionary, t: XBattler, c: Dictionary) -> bool:
	var random: XRandomStream = c.get("random")
	match str(cond.kind):
		"down":
			if not (t.hp <= 0.0 or t.is_dead()):
				return false
			if cond.get("once_per_fall", false):  # T570 R1：天启篇同一次归零只掷一次（多段攻击暂缓阵亡时后续命中不再掷）
				if t.revive_rolled.has(int(cond.state)):
					return false
				t.revive_rolled[int(cond.state)] = true
			return not cond.has("below") or (random != null and random.next_float("state_effect", "revive") < float(cond.below))
		"down_each":
			if random == null:
				return false
			if t.hp <= 0.0 and random.next_float("state_effect", "revive") > float(cond.above):
				return true
			return t.is_dead() and random.next_float("state_effect", "revive") > float(cond.above)
		"hp_zero_variable":
			return t.hp <= 0.0 and XState.current != null and XState.current.variable(int(cond.variable)) > float(cond.above)
	return false


static func _revive_amount(step: Dictionary, t: XBattler) -> float:
	if step.has("amount"):
		return float(step.amount)
	# 1725 新源 gainTp(target.maxTp())：max_tp 是方法，不是字段
	var base: float = t.max_tp() if str(step.param) == "max_tp" else float(t.get(str(step.param)))
	var value := base * float(step.rate)
	match str(step.get("round", "")):
		"floor":
			return floorf(value)
		"ceil":
			return ceilf(value)
	return value


## target.startAnimation：记进命中记录 state_anims [[动画, 持有者]]，由 battle_scene 在本次弹字前播。
static func _note_anim(animation: int, holder: XBattler, c: Dictionary) -> void:
	var record = c.get("record")
	if record is Dictionary:
		record["state_anims"] = record.get("state_anims", []) + [[animation, holder]]
	elif c.get("emit") is Callable and c.emit.is_valid():
		c.emit.call({"type": "regen", "target": holder, "hp": 0.0, "animation": animation, "state": int(c.get("state_id", 0))})  # 再生、回合阶段没有命中记录


## Game_Variables.setValue：编号不在 1..System.variables 长度-1 内的写入原版直接忽略（如 1683 号脚本）
static func _variable_writable(id: int) -> bool:
	return (id > 0 and id < XDB.system().get("variables", []).size()) or (id == 1683 and FIX_CRIMSON_1683)


## 护盾 React 后半段：target.startAnimation(动画)＋target.removeState(stateId)。动画记进命中记录 state_anims
## [[动画, 持有者]]，由 battle_scene 在本次弹字前播；移除走行动的资源上下文（removedStates 进结果槽，Remove 块随之触发）。
static func _break_shield(e: Dictionary, holder: XBattler, state_id: int, c: Dictionary) -> void:
	_note_anim(int(e.animation), holder, c)
	XTianqiWeakB3B.shield_broken(holder, state_id, c.get("user"))  # 弱者专属词条 摇光、沙和尚（T911）：她、他给的盾被打掉
	var resources: XResourceContext = c.get("resources")
	if resources != null:
		resources.remove_state(holder, state_id)
	else:
		holder.remove_state(state_id)


## Execute-only permanent writes. Native refresh runs after EVERY addParam,
## in the enclosing operation's resource domain (including nested death hooks).
static func _add_params(effect: Dictionary, ctx: Dictionary) -> void:
	var target: XBattler = ctx.target
	if effect.get("when") == "target_dead":
		if target == null:
			return
		# Native isDead also requires isAppeared. HP<=0 is an independent
		# short-circuit, so hidden HP0 still grants the permanent bonus.
		var death_state: bool = target.state_ids.has(1) and (not target is XEnemy or not (target as XEnemy).hidden)
		if not (target.hp <= 0.0 or death_state):
			return
	if not ctx.user is XActor:
		_diagnose(ctx.phase, int(ctx.state_id), ctx.holder, "param_add_actor_required")
		return
	var user: XActor = ctx.user
	if not user.can_add_param():
		return
	var previous := user.lifecycle_context
	user.lifecycle_context = ctx
	if effect.scale == "nanoha_adapt":
		# 1768 新源：CodexNanohaAdapt(user, share) 的适应成长软上限（steps 只作说明，数值见 XNanoha.adapt）
		XNanoha.adapt(user, float(effect.get("share", 1)))
		user.lifecycle_context = previous
		return
	for step in effect.steps:
		var amount := float(step.amount)
		if effect.scale == "level":
			amount *= user.level
		user.add_param(int(step.param), amount)
	user.lifecycle_context = previous


## Explicit preview markers cannot be overridden by execute=true. Resolve this
## before typestates, observer and diagnostics, as well as before mutation.
static func _execution_requested(holder: XBattler, ctx: Dictionary) -> bool:
	for inputs in [holder.lifecycle_context, ctx]:
		var resources: XResourceContext = inputs.get("resources")
		if bool(inputs.get("preview", false)) or (resources != null and resources.preview):
			return false
	return bool(ctx.get("execute", holder.lifecycle_context.get("execute", true)))


## 叠毒 Regenerate 整块：层数 = 层数 || 1（写回）；伤害式按来源能力算；target.gainHp(-伤害) 走护盾吸收与死亡结算。
## regenerateStateEffects 每个状态先 clearResult，所以每次用新的结果槽。弹字与动画经 ctx.emit 交给战斗记录。
static func _poison_tick(e: Dictionary, holder: XBattler, c: Dictionary, ctx: Dictionary) -> void:
	var stacks := _truthy_number(holder.state_data.get("_stackingPoison"))
	if stacks == 0.0:
		stacks = 1.0
	holder.state_data["_stackingPoison"] = stacks
	var run_ctx := c.duplicate()
	run_ctx.user = c.origin
	run_ctx.target = holder
	run_ctx.item = {}
	var out := PhaseValueProgram.new().run_phase(e.program, run_ctx, 0.0, true, {"stacks": stacks})
	if not out.available:
		_diagnose("regenerate", int(c.state_id), holder, "poison_tick_unavailable")
		return
	var rc: XResourceContext = ctx.resources
	# regenerateStateEffects clears this holder's result, while retaining the source domain.
	rc.seed_result(holder, XResourceContext.empty_result())
	var pass_mult := XTianqiResist.mech_rate(XAlienBattle.active_logic(), c.get("origin"), holder, "state:%d" % int(c.state_id))  # T889（D511）：按施加者面板算的叠毒过一次抗性
	var raw := float(out.value) * XTianqiSkillPeak.dot_mult(XAlienBattle.active_logic(), holder, int(c.state_id))  # T884：施放时 10 级以上的那几级
	if c.get("origin") is XActor and holder is XEnemy:
		raw *= XTianqiRunewords.dot_mult(c.get("origin"))  # T1010 P2-1：入殓师／致残之毒持续伤害数段
	rc.gain(holder, "hp", -XTianqiNoX6.scale_direct(c.get("origin"), holder, raw if pass_mult == 1.0 else floorf(raw * pass_mult)))  # 去全队 ×6：按我方能力算的绝对值直接扣血跟敌人血量缩 1/6（O-470）
	var r := rc.result(holder)
	if ctx.get("emit") is Callable and ctx.emit.is_valid():
		ctx.emit.call({"type": "regen", "target": holder, "hp": r.hpDamage, "animation": int(e.animation), "state": int(c.state_id)})
	# The translated original460-style block calls clearResult after its popup.
	rc.seed_result(holder, XResourceContext.empty_result())


## T491 西游档守卫：仅开关开启且已载入西游档（非天启篇）时生效，天启篇与无存档静态参照零改动。
static func _caocao_tianhu_active() -> bool:
	return PORT_CAOCAO_TIANHU and XState.current != null and not XTianqi.active(XState.current)


## T714 西游档守卫：仅西游档生效，天启篇与无存档静态参照零改动。
static func erudition_1450_active() -> bool:
	return FIX_ERUDITION_1450 and XState.current != null and not XTianqi.active(XState.current)


static func mystery_1446_1448_active() -> bool:
	return FIX_MYSTERY_1446_1448 and XState.current != null and not XTianqi.active(XState.current)


## T714：智识护符（4975→状态 1450 智识1）Establish。
## 保留主击的伤害、命中、暴击与状态结果槽；每段追加照原式 value * (0.8 + random * 0.4) 四舍五入，
## 经原有直接扣血链 rc.gain 结算并读取过盾后的伤害值，分别写入 r.extra、r.record_hp 与 r.combo_hp，
## 不再调 start_damage_popup（避免重复弹字）或清空主击结果槽。
static func _erudition_establish_1450(c: Dictionary) -> void:
	var rc: XResourceContext = c.get("resources")
	var user: XBattler = c.get("user")
	var target: XBattler = c.get("target")
	if rc == null or user == null or target == null:
		return
	var value := float(c.value)
	var item = c.get("item")
	var hit_type := int(item.get("hitType", 0)) if item is Dictionary else 0
	if not (value > 0.0 and hit_type in [1, 2] and (target is XActor) != (user is XActor)):
		return
	var cishu := mini(10, maxi(0, int(floorf(float(user.mmp) / 150000.0))))
	if cishu <= 0 or not target.is_alive():
		return
	var saved_result: Dictionary = rc.result(target).duplicate(true)
	var random: XRandomStream = c.get("random")
	var rec = c.get("record")
	var extras: Array = rec.get("extra", []).duplicate() if rec is Dictionary else []
	var extra_cap := XNanoha.popup_extra_cap()
	var combo_total: float = float(rec.get("combo_hp", rec.get("hp", 0.0))) if rec is Dictionary else 0.0
	var added_any := false
	for _i in cishu:
		if not target.is_alive():
			break
		var roll: float = random.next_float("state_effect", "establish:1450") if random != null else randf()
		if random != null and not random.error.is_empty():
			break
		var raw: float = XPower.js_round(value * (0.8 + roll * 0.4))
		rc.seed_result(target, XResourceContext.empty_result())
		rc.gain(target, "hp", -raw)
		var hit_res := rc.result(target)
		var affected := bool(hit_res.get("hpAffected", false))
		var dealt: float = float(hit_res.hpDamage) if affected else 0.0
		for sid in hit_res.get("addedStates", []):
			if not saved_result.addedStates.has(sid):
				saved_result.addedStates.append(sid)
		for sid in hit_res.get("removedStates", []):
			if not saved_result.removedStates.has(sid):
				saved_result.removedStates.append(sid)
		if rec is Dictionary and affected:
			if extra_cap < 0 or extras.size() < extra_cap:
				extras.append(dealt)
			rec.record_hp = float(rec.get("record_hp", 0.0)) + floorf(maxf(0.0, dealt))
			combo_total += dealt
			added_any = true
	rc.seed_result(target, saved_result)
	if rec is Dictionary and added_any:
		rec.extra = extras
		rec.combo_hp = combo_total


## T714：显示层按开关取 4977 神秘的构史诡秘说明（不改原表与装备实例，避免改写后的备注写入存档）。
## 西游档且开关开启时把旧诡秘说明替换为新说明；开关关闭或非西游档时保持／还原原说明。
static func mystery_armor_view(obj: Dictionary) -> Dictionary:
	if obj.is_empty():
		return obj
	var kind := str(obj.get("kind", ""))
	var is_armor := kind == "armor" or (kind == "" and obj.has("atypeId"))
	if not is_armor or int(obj.get("base", obj.get("id", 0))) != MYSTERY_ARMOR:
		return obj
	var active := mystery_1446_1448_active()
	var from_text := MYSTERY_OLD_TEXT if active else MYSTERY_NEW_TEXT
	var to_text := MYSTERY_NEW_TEXT if active else MYSTERY_OLD_TEXT
	if not str(obj.get("note", "")).contains(from_text):
		return obj
	var out := obj.duplicate()
	_patch_mystery_note_meta(out, from_text, to_text)
	return out


static func _patch_mystery_note_meta(rec_d: Dictionary, from_text: String, to_text: String) -> void:
	var note := str(rec_d.get("note", ""))
	if note.contains(from_text):
		rec_d.note = note.replace(from_text, to_text)
	var meta = rec_d.get("meta", {})
	if meta is Dictionary:
		var updated := {}
		var changed := false
		for k in meta.keys():
			var ks := str(k)
			var nk: Variant = ks.replace(from_text, to_text) if ks.contains(from_text) else k
			var v = meta[k]
			var nv: Variant = str(v).replace(from_text, to_text) if (v is String and str(v).contains(from_text)) else v
			if nk != k or nv != v:
				changed = true
			updated[nk] = nv
		if changed:
			rec_d.meta = updated


static func _handles_caocao_tianhu(phase: String, state_id: int, op: String) -> bool:
	if op != "js" or not _caocao_tianhu_active():
		return false
	return (state_id == CAOCAO_STATE and phase == "regenerate") \
		or (state_id == TIANHU_STATE and (phase == "apply" or phase == "react"))


## T491：曹操霸道真气（State 106）Regenerate（原版 v0.62.12 逐行移植）。
## origin 非角色时原版 origin.equips() 抛 TypeError 整块中止（不写 _stackingPoison、不扣血、不播动画）。
## 法宝「暗涌」（基础防具 3640）等级走 T490 共用读口 XEquipmentView.first_armor_level（99 级等价 888，受楼层上限压制）。
static func _caocao_regenerate_106(holder: XBattler, c: Dictionary) -> void:
	var origin: XBattler = c.origin
	if not (origin is XActor):
		return
	var level: float = float(XEquipmentView.first_armor_level((origin as XActor).equip_list(), CAOCAO_ARMOR))
	var stacks := _truthy_number(holder.state_data.get("_stackingPoison"))
	if stacks == 0.0:
		stacks = 1.0
	holder.state_data["_stackingPoison"] = stacks
	var damage1: float = float(origin.atk)
	var damage2: float = float(origin.mat)
	var damage3: float = float(origin.level)
	var damage: float = floorf(stacks * (damage1 + damage2) * damage3 * (1.0 + level))
	var rc: XResourceContext = c.resources
	rc.seed_result(holder, XResourceContext.empty_result())
	rc.gain(holder, "hp", -damage)
	var r := rc.result(holder)
	rc.start_damage_popup(holder)
	if c.get("emit") is Callable and c.emit.is_valid():
		c.emit.call({"type": "regen", "target": holder, "hp": r.hpDamage if r.hpAffected else 0.0, "animation": 130, "state": CAOCAO_STATE})
	rc.seed_result(holder, XResourceContext.empty_result())


## T491：天虎令气伤（State 1341）Apply（原版 v0.62.12 逐行移植）：
## target.addStateCounter(1341, 1); target.clampStateCounter(1341, 0, 10000);
static func _tianhu_apply_1341(holder: XBattler) -> void:
	var counters: Dictionary = holder.state_data.get("_stateCounter", {})
	var cur := _truthy_number(counters.get(str(TIANHU_STATE)))
	counters[str(TIANHU_STATE)] = clampf(cur + 1.0, 0.0, 10000.0)
	holder.state_data["_stateCounter"] = counters


## T491：天虎令气伤（State 1341）React（原版 v0.62.12 逐行移植）。
## 不修改主伤害 value；先按原版顺序抽一次 RNG（Math.random(1) < origin.cri）；
## 当 value > 0 且当前行动为技能（item.has("stypeId")）时，追加气伤扣血并弹字；
## 熟练度 7485 >= 1 时法宝「烽舞」（基础防具 3550）等级走 T490 共用读口 XEquipmentView.first_armor_level（99 级等价 888）。
static func _tianhu_react_1341(c: Dictionary) -> void:
	var target: XBattler = c.target
	var origin: XBattler = c.origin
	if target == null or origin == null:
		return
	var counters: Dictionary = target.state_data.get("_stateCounter", {})
	var d := _truthy_number(counters.get(str(TIANHU_STATE)))
	var b: float = float(origin.cri)
	var random: XRandomStream = c.get("random")
	var roll: float = random.next_float("state_effect", "react:1341") if random != null else 0.5
	# 原版：if (Math.random(1) < b) { c = origin.criticalMultiplierBonus() + 2; } else { c = 1; }
	# 及 var e = origin.elementAmplifyRate(1) + 1;（原版后续未引用 c 与 e，仅消耗一次 RNG，保留对拍顺序）
	var _unused_c: float = (XDamage.critical_multiplier_bonus(origin) + 2.0) if roll < b else 1.0
	var era: float = target.element_rate(1)
	var item = c.get("item")
	var is_skill: bool = item is Dictionary and item.has("stypeId")
	if float(c.value) > 0.0 and is_skill:
		var dmm: float = float(origin.atk) * 2.0 + float(origin.mhp)
		if dmm < 0.0:
			dmm = 0.0
		var origin_mdr: float = float(origin.mdr)
		var ddd: float = float(ceil(era * origin_mdr * dmm * (1.0 + d * 0.25) / 2.0)) if d != 0.0 else float(ceil(era * origin_mdr * dmm / 2.0))
		var mastery: int = origin.skillMasteryLevel(TIANHU_SKILL)
		if mastery >= 1:
			if not (origin is XActor):
				return  # 原版 origin.equips() 抛 TypeError 整块中止，不执行后续 gainHp
			var level: float = float(XEquipmentView.first_armor_level((origin as XActor).equip_list(), TIANHU_ARMOR))
			var ddw: float = float(mastery) * 1.0
			var ddmg: float = float(ceil(ddd * (ddw + level)))
			ddd += ddmg
		var rc: XResourceContext = c.resources
		rc.gain(target, "hp", -ddd)
		rc.start_damage_popup(target)
		_emit_result(target, rc, c)


## Game_Battler.addState：isStateAddable（活着、未抵抗、本结果槽没刚去掉它）才加；已有的只续回合，都记入 addedStates
static func _add_state(b: XBattler, id: int, ctx: Dictionary) -> void:
	var rc: XResourceContext = ctx.resources
	rc.add_state(b, id, ctx)


## user.gainHp/Mp/Tp(式) 逐句：式子按持有者（a）算，经原生 gain（护盾、结果槽、refresh）。
## 战斗外层没有行动结果槽时每块用新的（Battle／Victory 脚本前原版结果槽为空）。
static func _gain_steps(e: Dictionary, holder: XBattler, c: Dictionary, ctx: Dictionary) -> void:
	var rc: XResourceContext = ctx.resources
	for step in e.steps:
		var out := PhaseValueProgram.new().run_phase(step.program, c, 0.0, true)
		if not out.available:
			_diagnose(str(c.phase), int(c.state_id), holder, "gain_steps_unavailable")
			return
		rc.gain(holder, str(step.resource), float(out.value))


## JS「x || 默认」里 undefined／0／NaN 都算假
static func _truthy_number(v) -> float:
	if v == null:
		return 0.0
	var f := float(v)
	return 0.0 if is_nan(f) else f


## Four complete measured blocks. Preserve each native short circuit; queries
## never run on the other branch. In particular, party is the player party even
## for enemy attackers, and aliveMembers tests death-state membership, not HP.
static func _query_value(effect: Dictionary, ctx: Dictionary, execute: bool) -> float:
	var value := float(ctx.value)
	if effect.query == "defender_hp":
		if value <= 0.0 or not ctx.target is XEnemy:
			return value
		var target: XBattler = ctx.target if execute else XFormulaContext.clone_battler(ctx.target)
		return ceilf(value * 2.0) if target != null and target.hp / target.mhp < 0.2 else value
	if not _active({"cond": "positive", "hpOnly": true}, ctx):
		return value
	if effect.query == "element_contains":
		var user: XBattler = ctx.user if execute else XFormulaContext.clone_battler(ctx.user)
		if user == null:
			return value
		# T317：天启篇里元素 1（物理）已转无属性，破阵 1047／1048 默认都不挡（POZHEN_OFF），或改认伤害类型（POZHEN_BY_TYPE）；混合类两边都放行
		var by_type := XTianqiElements.pozhen_class(ctx.get("item", {}), int(effect.element))
		if by_type == "mixed":
			return value
		var has: bool = by_type == "physical" if by_type != "" else _query_elements(ctx, user).has(int(effect.element))
		if has == bool(effect.present):
			return 0.0
	elif effect.query == "party_alive":
		var party: Array = ctx.get("party_members", [])
		if not ctx.has("party_members") and XState.current != null:
			# Read already resolved members only: preview must not initialize slots
			# or lazily create real actors via XState.actor()/battle_members().
			for id in XState.current.battle_slots:
				var member = XState.current.actors.get(int(id))
				if member != null and XState.current.party.has(int(id)):
					party.append(member)
		if party.filter(func(member): return not member.state_ids.has(1)).size() == 1:
			return floorf(value * 1.5)
	return value


## installDamageElementRuntime.getItemElements: forced wins over null, then
## passive/attack/item elements, multiple and added, unique and range 1..15.
## Forced/added inputs are action-owned; future sequence support can pass them
## here without global mutable state. Current battle has no such sequence ops.
static func _query_elements(ctx: Dictionary, user: XBattler) -> Array:
	var item: Dictionary = ctx.item
	if user is XActor and user.actor_id == 172 and int(item.get("id", 0)) in [10234, 10235]:
		return [13]
	var elements: Array
	if ctx.has("forced_elements"):
		elements = ctx.forced_elements
	else:
		if user.trait_objects().any(func(obj): return str(obj.get("note", "")).to_upper().contains("<ELEMENT NULL>")):
			return []
		elements = XDamage.action_elements(item, user)
		elements.append_array(ctx.get("added_elements", []))
	var out := []
	for element in elements:
		if int(element) >= 1 and int(element) <= 15 and not out.has(int(element)):
			out.append(int(element))
	return out


static func _active(effect: Dictionary, ctx: Dictionary) -> bool:
	var dtype := int(ctx.get("item", {}).get("damage", {}).get("type", 0))
	var hp: bool = dtype in [1, 3, 5]
	if effect.has("skipTypes") and dtype in effect.skipTypes and ctx.get("target") is XEnemy:
		return false  # 只有天启篇难度被动的合成行带它（XTianqiNoX6，去全队 ×6）：打敌人的 HP 伤害不乘；打自己人（混乱）照旧 ×6。原版数据没有这个键
	if effect.has("skipTypesAny") and dtype in effect.skipTypesAny:
		return false  # 同上，不论目标（XTianqiBase.heal_skip_types，T214）：期四开着回复不乘 ×5，治疗目标是自己人
	if effect.has("onlySkills") and not (effect.onlySkills as Array).has(int(ctx.get("item", {}).get("id", 0))):
		return false  # 西游档利姆露专武确认段（T708 State 19635）：限缩专属 6 招，通用技能书不触发
	var cond := str(effect.get("cond", ""))
	var active: bool = ctx.value != 0.0 if cond == "nonzero" else ctx.value > 0.0 if cond == "positive" else ctx.value >= 0.0 if cond == "nonnegative" else false
	return active and (not effect.get("hpOnly", false) or hp)


## T205：带 skipTypes 的程序／查询（只有总账 live_confirm_rows 的 probe 副本带）打敌人时只留缩小那部分，放大的已按探针进③
static func _keep_down(effect: Dictionary, ctx: Dictionary, v: float) -> float:
	var dtype := int(ctx.get("item", {}).get("damage", {}).get("type", 0))
	return minf(v, float(ctx.value)) if effect.has("skipTypes") and dtype in effect.skipTypes and ctx.get("target") is XEnemy else v


static func _rounded(value: float, kind: String) -> float:
	return ceilf(value) if kind == "ceil" else floorf(value) if kind == "floor" else XPower.js_round(value)

## 一个状态一次调用的上下文。Battler 版（Game_Battler.customEffectEval）：user＝target＝持有者；
## Action 版（Game_Action.customEffectEval）：user＝attacker、target＝defender，item 为当前行动。
## origin：持有者身上该状态的来源，没有或已失效时回退为持有者（BSC stateOrigin 的无来源回退）。
static func context_for(phase: String, holder: XBattler, state_id: int, ctx := {}) -> Dictionary:
	# Preview cannot borrow real mutation capabilities, even inside a live callback.
	var inputs: Dictionary = holder.lifecycle_context.duplicate() if bool(ctx.get("execute", true)) else {}
	inputs.merge(ctx, true)
	var origin: XBattler = holder
	var ref = holder.state_origins.get(state_id)
	if ref is WeakRef and ref.get_ref() != null:
		origin = ref.get_ref()
	var c := {"phase": phase, "state_id": state_id, "holder": holder, "origin": origin, "execute": _execution_requested(holder, ctx)}
	if phase in ACTION_PHASES:
		c.merge({"attacker": inputs.get("attacker"), "defender": inputs.get("defender"), "item": inputs.get("item"),
			"user": inputs.get("attacker"), "target": inputs.get("defender")})
	else:
		c.merge({"user": holder, "target": holder})
	for key in ["item", "critical", "resources", "record", "random", "variables", "switches", "party_members", "forced_elements", "added_elements", "emit"]:
		if inputs.has(key):
			c[key] = inputs[key]
	return c


## 当前正在执行的上下文（栈顶）；不在分发中时为空字典
static func current() -> Dictionary:
	return _stack.back() if not _stack.is_empty() else {}


## 一个单位（我方含后备或敌群）逐成员分发 Battler 版 phase
static func run_unit(phase: String, members: Array, ctx := {}) -> void:
	for b in members:
		run(phase, b, ctx)


static func _diagnose(phase: String, state_id: int, holder: XBattler, op: String) -> void:
	var k := "%s|%d|%s" % [phase, state_id, op]
	if _seen.has(k):
		return
	_seen[k] = true
	diagnostics.append({"phase": phase, "state": state_id, "op": op, "holder": holder.display_name(),
		"kind": "untranslated" if op == "js" else "unknown_op"})
	if diagnostics.size() > DIAGNOSTIC_LIMIT:
		diagnostics.pop_front()


static func clear_diagnostics() -> void:
	diagnostics.clear()
	_seen.clear()


static func _reserve(id: int, b = null) -> void:
	if id == CE_WUJI_COUNTER and XTianqiHorsemen.counter_mult(XAlienBattle.active_logic(), b) <= 0.0:
		return  # 破产：这一下不计数，也就不还手
	_reserves.append(id)
	var who = XTianqiElements.holder()
	_reserve_hands[id] = weakref(who) if who is XBattler else null


static func reserve_hand(id: int):
	var w = _reserve_hands.get(id)
	return w.get_ref() if w is WeakRef else null


## 是否存在尚未转交单槽的状态预约公共事件
static func has_reserves() -> bool:
	return not _reserves.is_empty()


## 取走分发期间预约的公共事件（原版 $gameTemp 单槽，按次序交给 XBattleCommonEvent.reserve，后一个盖前一个）
static func take_reserves() -> Array[int]:
	var out := _reserves.duplicate()
	_reserves.clear()
	return out
