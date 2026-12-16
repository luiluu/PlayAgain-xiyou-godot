class_name XResourceContext
extends RefCounted
## Explicit action-owned gain/set/refresh chain for the currently ported capabilities (ShieldSystem included).
## Result slots store requested deltas; journal stores actual changes separately.
var random: XRandomStream
var journal: Array = []
var slots := {}
var labels := {}
var error := ""
var preview := false
## Frozen YEP Core uses its saved base refresh for map/menu TP setters.
var in_battle := true
var boss_output := XBossOutputContext.new()
## Host inputs without this context itself (avoid a reference cycle).
var lifecycle_inputs := {}
## startDamagePopup 当场深拷贝的弹字行（战斗者 -> popup_queue 行），之后 clearResult 也不影响
var started_popups := {}
## T730 A1（Kyo 12-06 卡顿）：奈叶补段期间置真（XNanoha.post_damage），_gain 那几下不拍 before／after 快照（记录里是空字典）。
## 游戏里读结算日志的只有璇「余辉」（只看回血行的 requestedDelta／actualDelta）和智能 AI 估护盾（看 shield 行），都不读快照。
var light := false

func state_context(b: XBattler) -> Dictionary:
	var ctx := lifecycle_inputs.duplicate()
	if b.lifecycle_context.get("resources") == self:
		ctx.merge(b.lifecycle_context, true)
	ctx.resources = self
	ctx.random = random
	ctx.execute = not preview
	ctx.preview = preview
	return ctx

## One explicit operation domain for state changes, including nested Apply/Remove effects.
func add_state(b: XBattler, id: int, inputs := {}) -> void:
	if preview or bool(inputs.get("preview", false)) or b == null:
		return
	if XXuanBattle.blocks_state(b, id):
		return  # 璇定星 addState 包装：挡一次硬控制（在 isStateAddable 之前）
	# Native isStateAddable checks appearance and the death state. Raw HP may
	# already be zero while refresh/_die still needs to attach state 1.
	var forced := XAlienBattle.forced_state(b, id) or XTianqiPlagueAlien.forced_state(b, id)  # 异化疫囊、囚厄：不可抵抗、本次移除过也照加；天启篇终焉疫源：我方减益免疫无效
	if b.state_ids.has(1) or (b is XEnemy and b.hidden) or (b.traits_set(XBattler.TRAIT_STATE_RESIST).has(id) and not forced):
		return
	if result(b).removedStates.has(id) and not forced:
		return
	if XLiuying.blocks_state(b, id):
		return  # 流萤 addState／isStateAddable 包装：负面免疫
	if XZhenhuo.blocks_state(b, id):
		return  # 至尊宝真火印记 addState 包装：角色不挂旧追击状态 109
	var context := state_context(b)
	context.merge(inputs, true)
	context.resources = self
	b.add_state_with_context(id, context.get("random"), context)

func remove_state(b: XBattler, id: int) -> void:
	if not preview and b != null:
		b.remove_state_with_context(id, state_context(b))


func publish() -> void:
	for b in slots:
		b.runtime_result = result(b).duplicate(true)

static func empty_result() -> Dictionary:
	return {"hpAffected": false, "hpDamage": 0.0, "mpDamage": 0.0, "tpDamage": 0.0,
		"success": false, "missed": false, "evaded": false, "critical": false, "addedStates": [], "removedStates": []}

static func popup_queue(r: Dictionary) -> Array:
	var out := []
	var base := {"hpAffected": r.hpAffected, "hpDamage": r.hpDamage, "mpDamage": r.mpDamage, "tpDamage": r.tpDamage,
		"missed": r.missed, "evaded": r.evaded, "addedStates": r.addedStates.duplicate(), "removedStates": r.removedStates.duplicate()}
	for kind in ["miss", "hp", "mp", "tp", "status"]:
		var active: bool = (r.missed or r.evaded) if kind == "miss" else r.hpAffected if kind == "hp" else r.mpDamage != 0 if kind == "mp" else r.tpDamage != 0 if kind == "tp" else not r.addedStates.is_empty() or not r.removedStates.is_empty()
		if not active:
			continue
		var row := base.duplicate(true)
		if kind != "hp": row.hpAffected = false
		if kind != "mp": row.mpDamage = 0.0
		if kind != "tp": row.tpDamage = 0.0
		if kind != "miss":
			row.missed = false
			row.evaded = false
		if kind != "status":
			row.addedStates = []
			row.removedStates = []
		else:
			row.hpDamage = 0.0
		out.append(row)
	return out

## YEP startDamagePopup：把此刻的结果按种类拷进弹字队列（死而复燃回血回蓝在 clearResult 前弹出）
func start_damage_popup(b: XBattler) -> void:
	started_popups[b] = started_popups.get(b, []) + popup_queue(result(b))

func result(b: XBattler) -> Dictionary:
	if not slots.has(b):
		slots[b] = empty_result()
	return slots[b]

func seed_result(b: XBattler, data: Dictionary) -> void:
	slots[b] = data.duplicate(true)
	for key in ["addedStates", "removedStates"]:
		slots[b][key] = slots[b][key].map(func(id): return int(id))

static func permanent(id: int) -> bool:
	var data := XDB.rec("States", id)
	var meta: Dictionary = data.get("meta", {})
	return meta.has("Permanent") or meta.has("永続ステート")

static func supported(b: XBattler) -> String:
	if b.has_meta("resource_hooks") and not b.get_meta("resource_hooks").is_empty():
		return "unregistered_resource_hooks"
	for state in b.states():
		if state.get("meta", {}).has("SC触发开关解除"):
			return "state_remove_switch_pending"
	return ""

func snapshot(b: XBattler) -> Dictionary:
	XActor.read_begin()  # 只读窗口缓存（O-348）
	var out := _snapshot_now(b)
	XActor.read_end()
	return out

func _snapshot_now(b: XBattler) -> Dictionary:
	return {"resources": [b.hp, b.mp, b.tp], "caps": [b.mhp, b.mmp, b.max_tp()], "states": b.state_ids.duplicate(),
		"stateTurns": b.state_turns.duplicate(true), "buffs": b.buffs.duplicate(), "buffTurns": b.buff_turns.duplicate(),
		"alive": not b.state_ids.has(1), "dead": b.state_ids.has(1), "immortal": b.immortal,
		"result": result(b).duplicate(true)}

## 谷雨 gainHp 包装（宿傩、异化之外）：直接治疗先取整；原 gainHp 之后，出战角色之前活着就把回血量记进生命储备
func gain(b: XBattler, resource: String, amount: float) -> Dictionary:
	if resource != "hp" or preview or not error.is_empty():
		return _gain(b, resource, amount)
	if amount < 0.0 and XBinding.blocks_hp_loss(b):
		return {}  # 绑定 gainHp 包装：璇附身期间不掉血
	if amount > 0.0 and XGuyu.rooted(b) and XGuyu.internal == 0:
		return {}  # 归根中不回血
	if amount > 0.0 and XXmasTreeBattle.blocks_heal(b):
		return {}  # T799 R1（P2-2）：圣诞树顶被挂上冻枝的队员不吃直接回血（心钢每轮回血、gainHp 正向）
	amount = XLiuying.heal_value(b, amount)  # 流萤 gainHp 包装（第 34 个）：击破印记受治疗 −10%/层
	var temp := XGuyu.isolated_begin() if amount < 0.0 else {}  # 不在行动里的扣血包一个临时事件（代命）
	amount = XGuyu.heal_value(amount)
	if amount < 0.0:
		amount = -XShieldLedger.hp_gain(b, -amount)  # 护盾账本 gainHp 包装（最外层）：账本先吸收
	var was_alive := b.is_alive() and b.hp > 0.0
	var entry := _gain(b, resource, amount)
	if error.is_empty():
		XGuyu.gained(b, amount, was_alive)
	XGuyu.isolated_end(temp)
	return entry

func _gain(b: XBattler, resource: String, amount: float) -> Dictionary:
	if not error.is_empty():
		return {}
	if not resource in ["hp", "mp", "tp"] or is_nan(amount) or is_inf(amount):
		error = "invalid_resource_request"
		return {}
	var unsupported := supported(b)
	if not unsupported.is_empty():
		error = unsupported
		return {}
	if resource == "hp":
		amount = XSukuna.heal(b, amount)  # 宿傩 gainHp 包装：带伤口（2637）的受治疗减半
	if XTianqiHorsemen.starved(b, resource, amount):
		return {}  # 天启四骑士：饥荒终焉「绝粮」，我方 MP、TP 在战斗中不能恢复
	amount = XTianqiFamineAlien.gain(b, resource, amount)  # 天启篇饥荒线异化：荒年者降回复、熬夜者降 TP 获得
	amount = XTianqiPlagueAlien.gain(b, resource, amount)  # 天启篇瘟疫线异化：终焉毒腺在场时中毒的人不能被治疗
	amount = XRiftAlien.gain(b, resource, amount)  # 漩涡阶段异化（西游）：荒年者在场时我方受到的回复打折
	if resource == "hp":
		amount = XTianqiBrand.heal(b, amount)  # 天启篇烙印虚不受补：各线削减之后再乘 0.5
		amount = XTianqiXinmoTraits.heal(b, amount)  # 天启篇心魔特点【逆流】（T318）：高血减半（不和虚不受补叠乘）、低血提高
	if XAlienBattle.route_gain(self, b, resource, amount):
		return {}  # 异化绝缘拒收外来恢复、舍身的生命恢复转给队友（gainHp／gainMp 包装）
	if resource == "hp" and XAlienBattle.route_life_gain(self, b, amount):
		return {}  # 异化空壳、嫁祸不吃治疗，嫁祸扣血由保护者付，连命结算到池（hpChange）
	if resource == "mp" and XAlienBattle.route_hollow_mp(b, amount):
		return {}  # 异化空壳回蓝变护盾（gainMp 包装）
	if resource == "hp" and amount < 0.0 and XAlienBattle.frame_blocks_hp(b):
		amount = 0.0  # 异化 gainHp 包装（Runtime wrapHp）：逆祷者的帧里对敌人扣血归零
	elif resource == "hp" and amount < 0.0 and not boss_output.is_settled(b, "hp"):
		amount = -XAlienBattle.frame_outgoing(-amount)  # 同一包装：不在 executeHpDamage 里的行动帧扣血也吃烈变／小怪异化加成
	# 同一包装末尾：不在任何 executeHpDamage 里（原版 executeDepth 是全局的）时，按实际掉的生命给镜骸记账（frame_record）
	var mirror_hp := b.hp if resource == "hp" and amount < 0.0 and not preview and boss_output.settled.is_empty() else -1.0
	var before := {} if light else snapshot(b)
	var requested := amount
	if amount < 0.0:
		amount = -boss_output.loss_value(b, resource, -amount)
	boss_output.enter_direct(b, resource)
	var shown := amount
	# 扣血先吸收护盾，击穿后剩余减半。敌人走 ShieldSystem 的 gainHp 钩子，结果槽记减免后；角色的 gainHp 是
	# krz_state_re 在 Game_Actor 上的自有方法（盖过后装的 gainHp 钩子），结果槽记原值，由 setHp 钩子减免实际扣量。
	if resource == "hp" and amount < 0.0:
		amount = -b.absorb_shield(-amount)
		if not b is XActor:
			shown = amount
	var r := result(b)
	r[resource + "Damage"] = -shown
	if resource == "hp":
		r.hpAffected = true
	var old: float = b.get(resource)
	# YEP Core setters skip refresh for an exactly unchanged input, after gain writes slots.
	_set_resource(b, resource, old + amount)
	boss_output.leave_direct()
	# KRZ 收到 Boss 缩放后的值；敌人 gainHp 另在 ShieldSystem 吸收之后才进入 KRZ。
	# 角色 gainHp 自有包装收到护盾前值。取整／敌人护盾归零均不额外置 dirty。
	if shown != 0.0:
		b.param_mark_dirty_resource()  # T576：只有资源写入，技能表不换代（SKILLS_HOLD 关时同 param_mark_dirty）
	var after := {} if light else snapshot(b)
	var entry := {"receiver": labels.get(b, "b"), "resource": resource, "requestedDelta": requested,
		"actualDelta": float(b.get(resource)) - old, "before": before, "after": after}
	journal.append(entry)
	if mirror_hp >= 0.0:
		XAlienBattle.frame_record(b, mirror_hp - b.hp)
	XAlienBattle.after_gain(b, resource)  # 异化 hpChange 末尾：同步生命池与嫁祸者
	if resource == "hp" and not preview and in_battle:
		XXmasStockingBattle.after_guard()  # T808 平安夜：扣血收尾后立即全队回 50% 并记 99 级先手
	return entry

## O-282（并入原「O-282（原「流萤遮住角色 setHp」）」，rules-newsrc4）：角色身上更早的自有重写遮住后装在基类上的 HP 包装（原版代码错误，装载次序副作用）。
## - setHp：installLiuyingRuntime（模块 33）在 Game_Actor.prototype 上另定义 setHp，之后装的 Game_BattlerBase.setHp 包装
##   （异化 Runtime 35、Advanced 37、谷雨 40、护盾账本 41）对角色全走不到；插件期的原生 ShieldSystem 在它里面，照旧按合计挡。
## - gainHp：krz_state_re 在 Game_Actor.prototype 上的 gainHp 捕获插件期的 Game_Battler.gainHp，之后 alias 在 Game_Battler 上的
##   账本 gainHp 包装对角色走不到（谷雨 entrances、异化 Advanced 自己补了 Game_Actor，不受影响）。
## true＝这些包装照旧对角色生效（修正）；false＝照 v0.62.12 原版：角色 setHp 跳过异化、谷雨；角色 gainHp／setHp 账本不扣、
## 原生按合计白挡（XShieldLedger.hp_gain 回退支，参照 tests/fixtures/shield_ledger_oracle_v062.json）
static var o_actor_hp_wrappers := true

## 原版 setHp／setMp：护盾在 setter 内处理；不写伤害槽、不做 gain 末尾 dirty。
func set_resource(b: XBattler, resource: String, value: float) -> Dictionary:
	if not error.is_empty():
		return {}
	if not resource in ["hp", "mp", "tp"] or is_nan(value) or is_inf(value):
		error = "invalid_resource_request"
		return {}
	var unsupported := supported(b)
	if not unsupported.is_empty():
		error = unsupported
		return {}
	var wrapped := o_actor_hp_wrappers or not b is XActor
	if resource == "hp" and not preview:
		if wrapped and value > 0.0 and XGuyu.rooted(b) and XGuyu.internal == 0:
			return {}  # 谷雨 setHp 包装：归根中抬不起生命
		if value < b.hp:
			value = b.hp - XShieldLedger.hp_gain(b, b.hp - value)  # 护盾账本 setHp 包装（最外层）：账本先吸收（O-282 回退支在 hp_gain 里按合计白挡）
	if resource == "hp" and wrapped:
		if XAlienBattle.routes_set_hp(b):
			return gain(b, "hp", value - b.hp)  # 异化 setHp 包装：生命池、嫁祸、空壳、舍身、绝缘按 gainHp(差值) 走
		if value < b.hp and XAlienBattle.frame_blocks_hp(b):
			value = b.hp  # 异化 setHp 包装（Runtime）：逆祷者的帧里对敌人压低生命无效
		elif value < b.hp and not boss_output.is_settled(b, "hp"):
			value = b.hp - XAlienBattle.frame_outgoing(b.hp - value)  # 同一包装：帧里压低生命按烈变／小怪异化加成
	var before := snapshot(b)
	var old: float = b.get(resource)
	_set_resource(b, resource, value)
	var entry := {"receiver": labels.get(b, "b"), "resource": resource, "requestedValue": value,
		"actualDelta": float(b.get(resource)) - old, "before": before, "after": snapshot(b)}
	journal.append(entry)
	if resource == "hp" and not preview and in_battle:
		XXmasStockingBattle.after_guard()  # T808 平安夜：setHp 扣血收尾后立即全队回 50% 并记 99 级先手
	return entry

func _set_resource(b: XBattler, resource: String, value: float) -> void:
	var old: float = b.get(resource)
	if value < old:
		value = old - boss_output.loss_value(b, resource, old - value)
	boss_output.enter_direct(b, resource)
	if resource == "hp" and value < old:
		value = old - b.absorb_shield(old - value)
	if resource == "hp" and value < old:
		value = old - XTianqiGojoTrial.final_loss(b, old - value, not preview)  # 天启篇五条悟试炼怀玉：Boss 输出、护盾吸收之后，只截落到生命上的那部分：觉醒前致命留 1 点、甚尔影子只有茈能打倒（不在试炼原样）
		value = old - XFleeSpirit.final_loss(b, old - value, not preview)  # T787：逃跑之灵任何致命扣血截断留 1 点并触发当场逃跑
		value = old - XXmasStockingBattle.final_loss(null, b, old - value, not preview and in_battle)  # T808 平安夜：持续伤害与资源上下文扣血统一拦截，致命留 1 点（机制即死不走此处）
	# YEP compares the requested input before refresh/clamp; an equal input does no refresh.
	if value != old:
		b.set(resource, value)
		if resource == "hp" and value < old:
			XLiuying.note_hp_loss(b)  # 流萤 setHp 包装：掉血叠萤火印记
		if resource == "tp" and not in_battle:
			_refresh_base(b)
		else:
			refresh(b)
	boss_output.leave_direct()

## 公式 a.addShield(x)／b.addShield(x)：不写结果槽；逐句记录里 resource 记 shield，前后快照照常（快照不含护盾，另记 shieldBefore／shieldAfter）。
func add_shield(b: XBattler, amount: float) -> Dictionary:
	if not error.is_empty():
		return {}
	var before := snapshot(b)
	var old := b.shield
	b.add_shield(amount)
	var entry := {"receiver": labels.get(b, "b"), "resource": "shield", "requestedDelta": amount,
		"actualDelta": b.shield - old, "shieldBefore": old, "shieldAfter": b.shield, "before": before, "after": snapshot(b)}
	journal.append(entry)
	return entry

func silent_gain(b: XBattler, resource: String, amount: float) -> void:
	# MV gainSilentTp calls setTp/refresh without overwriting the formula's TP slot.
	var old: float = b.get(resource)
	if old + amount != old:
		b.set(resource, old + amount)
		refresh(b)

## refresh 次数（只给测试数：T135 战斗 313 少了多余的 refresh）
static var refresh_total := 0

func refresh(b: XBattler) -> void:
	refresh_total += 1
	if XBattleLogic.STALE_REFRESH_POINTS:
		XBattleLogic.stale_refreshed(b)  # raven5（审查 45 P3-2）：setHp／setMp／setTp 与状态增减的 refresh 重建特性缓存
	var previous := b.lifecycle_context
	b.lifecycle_context = state_context(b)
	var was_dirty := b.effect_dirty
	# O-395：一次 refresh（卸掉不能穿的、抹掉免疫的状态、夹 HP／MP／TP、同步阵亡、重建被动缓存）读的是同一名角色的
	# 特性、三项上限、技能表，包进一个只读窗口（O-348 的机制）：这些表只算一次；中间真改了东西（卸装、抹状态、
	# 夹到了值、加减阵亡）当场作废。REFRESH_WINDOW = false 照原来各算各的。
	var base := not (not b is XEnemy and XBattler._adding_state)
	if REFRESH_WINDOW:
		b.param_refresh()
		XActor.read_begin()
		if b is XActor:
			b.release_to_party()
		if base:
			_refresh_base(b)
	else:
		_refresh_type_before(b)
		if base:
			_refresh_base(b)
	# The base/actor refresh reaches the global add lock; enemy's saved alias
	# still reaches the base clamp. Both retain their outer KRZ refresh work.
	if base:
		var alive_before := not b.state_ids.has(1)
		var gen_before := XActor._read_gen
		var blocked_before := b.resource_death_blocked
		_refresh_death(b)
		if gen_before != XActor._read_gen or blocked_before != b.resource_death_blocked:
			XActor.read_touch()  # 加减了阵亡状态（或倒下标记变了）：窗口里记的值作废（REFRESH_WINDOW）
		if was_dirty and alive_before and b.state_ids.has(1):
			# krz：这次 refresh 只把列表标脏、用时才重建，所以死亡清掉的状态不再进列表；没标脏时旧列表照用（state_effects_probe revive.blocks）
			b.effect_lists.clear()
			b.effect_snapshot_valid = false
			XActor.read_touch()
	_refresh_type_after(b)  # 被动缓存重建也在窗口里：和前半段共用同一份技能表（中间没写入时）
	if REFRESH_WINDOW:
		XActor.passive_touch()  # 被动缓存换了新的（它不是技能表、特性表的输入：整批加减里不作废跨步保留的表）
		XActor.read_end()
	XLiuying.after_refresh(b)  # 流萤 refresh 包装：负面免疫中清掉绕过 addState 的负面状态
	b.lifecycle_context = previous

static var REFRESH_WINDOW := true

func _refresh_type_before(b: XBattler) -> void:
	b.param_refresh()
	if b is XActor:
		b.release_to_party()

func _refresh_base(b: XBattler) -> void:
	var resisted := b.traits_set(XBattler.TRAIT_STATE_RESIST)
	for id in b.state_ids.duplicate():
		if resisted.has(id) and not XLiuying.keeps_resisted(b, id) and not XXmasTreeBattle.forced(b, id):  # 流萤 stateResistSet 包装：强制眩晕期间不抹；T799 R1 圣诞挂树不抹
			b.state_ids.erase(id)
			b.state_turns.erase(id)
			XActor.read_touch()  # 抹了状态：只读窗口里记的值作废（REFRESH_WINDOW）
	# 值没变就不写：hp／mp／tp 的写入器只做一件事（作废只读窗口缓存），没变的写入不算写入（REFRESH_WINDOW）
	var hp := clampf(b.hp, 0.0, b.mhp)
	if hp != b.hp or is_nan(hp) or not REFRESH_WINDOW:
		b.hp = hp
	var mp := clampf(b.mp, 0.0, b.mmp)
	if mp != b.mp or is_nan(mp) or not REFRESH_WINDOW:
		b.mp = mp
	var tp := clampf(b.tp, 0.0, b.max_tp())
	if tp != b.tp or is_nan(tp) or not REFRESH_WINDOW:
		b.tp = tp

func _refresh_death(b: XBattler) -> void:
	var r := result(b)
	if b.hp == 0.0 and not b.state_ids.has(1) and not b.immortal and not b.traits_set(XBattler.TRAIT_STATE_RESIST).has(1) and not r.removedStates.has(1):
		var ctx := state_context(b)
		ctx.duration_key = str(labels.get(b, "b")) + ":1"
		b.add_state_with_context(1, random, ctx)
	elif b.hp > 0.0 and b.state_ids.has(1):
		b.remove_state_with_context(1, state_context(b))
	b.resource_death_blocked = b.hp == 0.0 and not b.state_ids.has(1)

func _refresh_type_after(b: XBattler) -> void:
	if b is XActor or b is XEnemy:
		b.refresh_passive()
	# KRZ's outer type refresh clears need_refresh even when death's nested
	# addState marked it again. gain() marks dirty only after this returns.
	b.effect_dirty = false
	b.param_dirty = false
