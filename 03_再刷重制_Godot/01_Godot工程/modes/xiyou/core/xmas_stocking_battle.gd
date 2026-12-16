class_name XXmasStockingBattle
extends RefCounted
## 【cc·T802·未经审查】圣诞活动 G 卡：圣诞老人的红袜子「平安夜」（D353～D374，只西游档，天启篇零改动）。
## 依据：重制设定/圣诞活动_v0.6_整理稿.md 红袜子行；协作交接/核查报告/圣诞_接口审_小o.md P1-10、P2-6、3.4、第六节 G 行。
##
## 平安夜：每场战斗全队一次（两人都穿红袜也只一次），有队员受到致命伤时，袜子替他挡下（留 1 点生命），
## 然后全队存活队员各回复自己最大生命的 50%（不复活）；机制即死（挂满树）和脚本加死亡状态不挡；
## 红袜子穿戴者 99 级起，被挡下的人下一回合必定先手（排序见 XXmasMountBattle.pick_index）。
##
## 口径（接口审 3.4 ＋ T808 扩展至持续伤害）：
## - 统一挂在 XResourceContext._set_resource 的真实扣血点（紧随护盾账本、Boss 输出缩放、原生护盾吸收之后，与 XTianqiGojoTrial / XFleeSpirit 同层）：
##   覆盖直接受击（battle_logic._execute_hp_damage）、全部 YEP_X_ExtDoT 持续伤害（XExtDot.tick：中毒／灼烧／出血／火海等）、
##   状态 Regenerate／TurnEnd 脚本持续伤害（XStateEffects：叠毒等）及所有经资源上下文落血的战斗伤害；
##   另在绕过资源上下文直写生命的两处西游持续伤害（XRiftAlien 毒腺中毒、XAlienBattle._lose_hp 腐蚀）复用同一 lethal_guard／after_guard。
##   护盾够厚（全吸收）不触发、不耗次数；预览态（preview）不触发。
## - 不经扣血结算的机制即死照旧不挡：挂满树机制败北（XXmasTreeBattle.all_hung）、直接附加死亡状态 1（add_state(1)）、丧钟即死等。
## - 回复走独立 XResourceContext（不覆写外层伤害槽与 boss_output 栈；被挂在冻枝上的人照 XXmasTreeBattle.blocks_heal 不回）。
##
## 可回退开关：ENABLED = false 时整段短路（照原样扣血）。

static var ENABLED := true

const EVE_HEAL_RATE := 0.50      # 已定：全队回复 50% 最大生命
const EVE_FIRST_LEVEL := 99      # 已定：穿戴者 99 级起被挡下的人下回合先手
const META := "xmas_stocking_battle"
## 本场战斗逻辑弱引用（给 XStateEffects 自建的 XResourceContext 找回当前战斗，不留强引用）
static var _logic_ref: WeakRef = null


static func active_logic():
	return _logic_ref.get_ref() if _logic_ref != null else null


static func xmas_register_records() -> void:
	if not ENABLED:
		return
	XXmasRecords.register_rec("States", XXmas.STATE_EVE_FIRST, _build_state_eve_first(), true)


static func _build_state_eve_first() -> Dictionary:
	# 纯标记：下回合必定先手（实际排序看 logic 上的记账，状态只给侧栏看；回合末由本模块摘掉）
	return XXmasGearBattle._base_state(XXmas.STATE_EVE_FIRST, "平安夜·先手", [], 1, 1, 0, 0)


static func _logic_ok(logic) -> bool:
	return ENABLED and XXmasGear.ENABLED and logic != null and XXmas.is_xiyou_save(logic.state)


static func _store(logic) -> Dictionary:
	if not logic.has_meta(META):
		logic.set_meta(META, {"used": false, "pending": [], "first": {}, "logs": []})
	return logic.get_meta(META)


static func used(logic) -> bool:
	return logic != null and logic.has_meta(META) and bool(logic.get_meta(META).get("used", false))


## 出战的红袜子穿戴者（活着的优先，几人都穿取等级最高的——R1 P3-3，99 级先手看它；被打的人自己穿着也算）
static func _wearer(logic, t: XBattler) -> XActor:
	var dead_hit: XActor = null
	var best: XActor = null
	for a in logic.actors:
		if not (a is XActor) or not XXmasGearBattle.has_gear(a, "armor", XXmas.ARMOR_STOCKING):
			continue
		if a.is_alive():
			if best == null or a.level > best.level:
				best = a
		elif is_same(a, t):
			dead_hit = a
	return best if best != null else dead_hit


## 开战清本场账（setup 末尾）
static func battle_setup(logic) -> void:
	if logic != null and logic.has_meta(META):
		logic.remove_meta(META)
	_logic_ref = weakref(logic) if logic != null and XXmas.is_xiyou_save(logic.state) else null


## 扣血末端：loss＝这一下真正要落到 HP 的量（护盾、真气、蛮骨之后）。致命且本场还没用过就改成留 1 点。
static func lethal_guard(logic, t: XBattler, loss: float, live := true) -> float:
	if loss <= 0.0 or not (t is XActor) or not _logic_ok(logic):
		return loss
	if not logic.actors.has(t) or t.is_dead() or t.hp <= 0.0 or loss < t.hp:
		return loss
	if used(logic):
		return loss
	var w := _wearer(logic, t)
	if w == null:
		return loss
	if live:
		var st := _store(logic)
		st.used = true
		(st.pending as Array).append({"saved": t, "wearer": w})
	return maxf(0.0, t.hp - 1.0)


## 供 XResourceContext._set_resource 调用的统一扣血拦截入口（覆盖直接受击与全部资源上下文持续伤害）
static func final_loss(logic, b: XBattler, loss: float, live := true) -> float:
	if not live or loss <= 0.0 or not (b is XActor):
		return loss
	var lg = logic if logic != null else active_logic()
	if lg == null:
		return loss
	return lethal_guard(lg, b, loss, true)


## 扣血写完之后：给全队回血、记 99 级先手（同一下里只做一次；使用独立资源上下文，不覆写外层伤害槽）
static func after_guard(logic = null) -> void:
	var lg = logic if logic != null else active_logic()
	if lg == null or not lg.has_meta(META):
		return
	var st := _store(lg)
	var pending: Array = st.pending
	if pending.is_empty():
		return
	st.pending = []
	for p in pending:
		var saved: XActor = p.saved
		var w: XActor = p.wearer
		var logs: Array = st.logs
		logs.append({"type": "battle_text", "text": "【平安夜】圣诞老人的红袜子替 %s 挡下致命一击，全队生命得以回复！" % saved.display_name()})
		for a in lg.actors:
			if not (a is XActor) or not a.is_alive():
				continue
			var amount := floorf(float(a.mhp) * EVE_HEAL_RATE)
			var before: float = a.hp
			if amount > 0.0:
				var rc: XResourceContext = lg._new_lifecycle_resources()
				rc.labels[a] = lg.stable_id(a)
				rc.seed_result(a, a.runtime_result)
				rc.gain(a, "hp", amount)
				lg._finish_lifecycle_operation(rc, a)
			var healed: float = a.hp - before
			if healed > 0.0:
				logs.append({"type": "regen", "target": a, "hp": -healed, "views": lg.views([a])})
		if w.level >= EVE_FIRST_LEVEL and saved.is_alive():
			st.first[saved] = int(lg.turn) + 1
			saved.add_state(XXmas.STATE_EVE_FIRST)
			logs.append({"type": "battle_text", "text": "【平安夜】%s 下回合必定先手！" % saved.display_name()})


## 本回合（ahead＝1 为下回合）有先手标记的角色（按 logic.actors 顺序）
static func first_actors(logic, ahead := 0) -> Array:
	var out := []
	if logic == null or not logic.has_meta(META) or not _logic_ok(logic):
		return out
	var first: Dictionary = _store(logic).first
	for a in logic.actors:
		if first.has(a) and int(first[a]) == int(logic.turn) + ahead:
			out.append(a)
	return out


## 回合结束：用过的先手标记摘掉（只管标记的那一回合）
static func turn_end(logic) -> void:
	if logic == null or not logic.has_meta(META):
		return
	var first: Dictionary = _store(logic).first
	for a in first.keys():
		if int(first[a]) <= int(logic.turn):
			first.erase(a)
			if a is XBattler and a.is_state_affected(XXmas.STATE_EVE_FIRST):
				a.remove_state(XXmas.STATE_EVE_FIRST)


static func take_logs(logic) -> Array:
	if logic == null or not logic.has_meta(META):
		return []
	var st := _store(logic)
	var out: Array = st.logs
	st.logs = []
	return out


static func end_battle(logic) -> void:
	if _logic_ref != null and _logic_ref.get_ref() == logic:
		_logic_ref = null
	if logic == null or not logic.has_meta(META):
		return
	for a in (_store(logic).first as Dictionary).keys():
		if a is XBattler and a.is_state_affected(XXmas.STATE_EVE_FIRST):
			a.remove_state(XXmas.STATE_EVE_FIRST)
	logic.remove_meta(META)
