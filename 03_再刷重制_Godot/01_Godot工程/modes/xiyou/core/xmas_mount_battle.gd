class_name XXmasMountBattle
extends RefCounted
## 【cc·T802·未经审查】圣诞活动 G 卡：五只活动坐骑的战斗特效、灵影先手与圣诞共用战斗日志（D353～D374，只西游档，天启篇零改动）。
## 依据：重制设定/圣诞活动_v0.6_整理稿.md 特殊挑战掉落（坐骑）表；协作交接/核查报告/圣诞_接口审_小o.md P1-8、P2-6、3.4、第六节 G 行。
##
## 1. 凛冬巨型雪橇犬（8211）雪原冲撞：每回合开始（排顺序之前）每位穿戴者各掷一次，命中就扑向随机一名敌人，
##    造成伤害并眩晕一回合（状态 19714，尊重状态免疫与状态有效度）。
## 2. 圣冬麋鹿（8212）鹿角回击：穿戴者被敌人的伤害行动打中（还活着）时顶回去一下，被顶中的敌人受治疗大幅降低（状态 19704，rec ×0.3）。
##    同一次敌方行动对同一穿戴者只顶一次（多段、全体技都一样）；回击不走 apply，不会再引发反击、挂灯、之影。
## 3. 圣冬麋鹿王（8213）冬王威压：全队只算一份；每回合开始给敌方全体叠一层（最多 3 层，攻击、魔攻各 −10%／层），
##    只看状态免疫，不掷状态有效度（光环性质）；19705／19716／19717 三档状态互换。
## 4. 圣诞老人的雪橇（8214）礼物雨：全队只算一份；每回合结束随机两名存活队员（不重复，挂在冻枝上的不选）
##    生命、魔法、TP 回满，挂「礼物雨」（19706，物理／魔法承伤 ×0.5）两回合，再被祝福只刷新回合、不叠加。
## 5. 圣冬雪夜灵影（8215）：全队只算一只；骑手活着且能行动时，本回合骑手先出手，其余我方全部先于敌方。
##    实现成「取下一位时按优先层挑」（pick_index），不改 current_order 本身：骑手中途倒下／被控，剩下的队列立刻回到自然顺序；
##    追加行动、插队、复活插回的项都留在队列里，只是轮到谁按优先层定，行动次数不变。偷袭首回合队列里本来就没有我方，照旧。
##    优先层：平安夜 99 级先手标记的人 ＞ 灵影骑手 ＞ 其余我方（仅灵影生效时）＞ 敌方。
##    灵影的 1691 封印豁免在 XXmasGear.seal_ok（T798），三条混沌神话在 XXmasGear 合成（不在本卡）。
##
## 另：收拢 F 卡（XXmasGearBattle）after_apply 的记录与本卡记录，转成画面认得的 regen／collapse／battle_text（take_logs）。
##
## 可回退开关：ENABLED = false 时五只坐骑特效与灵影先手全部短路（PREEMPT 单独管先手）。

static var ENABLED := true
static var PREEMPT := true

const STATE_DOG_STUN := 19714          # 雪原冲撞眩晕（本卡新占，19701～19740 段内）
const STATE_PRESSURE_2 := 19716        # 冬王威压第 2 层
const STATE_PRESSURE_3 := 19717        # 冬王威压第 3 层
const PRESSURE_STATES := [XXmas.STATE_WINTER_PRESSURE, STATE_PRESSURE_2, STATE_PRESSURE_3]

const DOG_CHANCE := 0.30               # 占位：雪原冲撞每回合几率
const DOG_RATE := 1.50                 # 占位：雪原冲撞伤害 × max(atk, mat)
const ELK_RATE := 0.80                 # 占位：鹿角回击伤害 × max(atk, mat)
const ELK_HEAL_DOWN := 0.30            # 占位：被顶中受治疗 ×0.3（大幅降低）
const ELK_HEAL_DOWN_TURNS := 2         # 占位：受治疗降低持续 2 回合
const PRESSURE_STEP := 0.10            # 占位：冬王威压每层攻击、魔攻 −10%
const PRESSURE_MAX := 3                # 已定：最多三层
const GIFT_COUNT := 2                  # 已定：随机两名
const GIFT_DR := 0.50                  # 已定：承伤减半
const GIFT_TURNS := 2                  # 已定：两回合

const META := "xmas_mount_battle"


# ==== 表外记录 ====

static func xmas_register_records() -> void:
	if not ENABLED:
		return
	XXmasRecords.register_rec("Skills", XXmas.SKILL_SLED_CHARGE, XXmasGearBattle._base_skill(XXmas.SKILL_SLED_CHARGE, "雪原冲撞", XXmasGearBattle.ELEM_ICE, 1), true)
	XXmasRecords.register_rec("Skills", XXmas.SKILL_ANTLER_COUNTER, XXmasGearBattle._base_skill(XXmas.SKILL_ANTLER_COUNTER, "鹿角回击", 0, 1), true)
	XXmasRecords.register_rec("States", STATE_DOG_STUN, XXmasGearBattle._base_state(STATE_DOG_STUN, "雪原震晕", [], 1, 1, 2, 4), true)
	XXmasRecords.register_rec("States", XXmas.STATE_ANTLER_HEAL_DOWN, XXmasGearBattle._base_state(XXmas.STATE_ANTLER_HEAL_DOWN, "鹿角创伤",
		[{"code": 23, "dataId": 2, "value": ELK_HEAL_DOWN}], ELK_HEAL_DOWN_TURNS, ELK_HEAL_DOWN_TURNS, 2, 0), true)
	for i in range(PRESSURE_STATES.size()):
		var rate := 1.0 - PRESSURE_STEP * float(i + 1)
		XXmasRecords.register_rec("States", int(PRESSURE_STATES[i]), XXmasGearBattle._base_state(int(PRESSURE_STATES[i]), "冬王威压·%s" % ["一", "二", "三"][i],
			[{"code": 21, "dataId": 2, "value": rate}, {"code": 21, "dataId": 4, "value": rate}], 1, 1, 0, 0), true)
	XXmasRecords.register_rec("States", XXmas.STATE_GIFT_RAIN_DR, XXmasGearBattle._base_state(XXmas.STATE_GIFT_RAIN_DR, "礼物祝福",
		[{"code": 23, "dataId": 6, "value": GIFT_DR}, {"code": 23, "dataId": 7, "value": GIFT_DR}], GIFT_TURNS, GIFT_TURNS, 2, 0), true)


# ==== 基础 ====

static func _logic_ok(logic) -> bool:
	return ENABLED and XXmasGear.ENABLED and logic != null and XXmas.is_xiyou_save(logic.state)


## R1 P3-1：取人顺序只看西游档＋圣诞装备总开关；坐骑开关（ENABLED）只管灵影骑手（spirit_rider 自己判），
## 单关坐骑时平安夜 99 级先手照常（平安夜自己的开关在 XXmasStockingBattle.first_actors 里判）。
static func _order_ok(logic) -> bool:
	return XXmasGear.ENABLED and logic != null and XXmas.is_xiyou_save(logic.state)


static func _store(logic) -> Dictionary:
	if not logic.has_meta(META):
		logic.set_meta(META, {"logs": [], "seq": 0, "elk_done": {}})
	return logic.get_meta(META)


static func _wearers(logic, base_id: int, need_move := false) -> Array:
	var out := []
	for a in logic.actors:
		if a is XActor and a.is_alive() and XXmasGearBattle.has_gear(a, "armor", base_id) and (not need_move or logic.can_move(a)):
			out.append(a)
	return out


static func _rule_float(logic, tag: String) -> float:
	return float(logic._rule().next_float("xmas_mount", tag))


static func _push(logic, entries: Array) -> void:
	if entries.is_empty() or logic == null:
		return
	(_store(logic).logs as Array).append_array(entries)


# ==== 灵影先手 ====

## 本回合起作用的灵影骑手：出战、活着、能行动、穿着灵影的第一位（多人穿也只算一只）
static func spirit_rider(logic) -> XActor:
	if not PREEMPT or not _logic_ok(logic):
		return null
	var w := _wearers(logic, XXmas.ARMOR_MOUNT_SPIRIT, true)
	return w[0] if not w.is_empty() else null


## 下一位从 order 的第几项取：平安夜先手 ＞ 骑手 ＞ 其余我方（灵影生效时）＞ 其余。没有优先效果返回 0（照原队列）。
## ahead＝1 给 OTB 条预览下个回合用（先手标记看下回合，骑手按现在的状态估，实际下回合重判）。
static func pick_index(logic, order: Array, ahead := 0) -> int:
	if order.is_empty() or not _order_ok(logic):
		return 0
	var first := XXmasStockingBattle.first_actors(logic, ahead)
	var rider := spirit_rider(logic)
	if first.is_empty() and rider == null:
		return 0
	var best := 0
	var best_rank := 99
	for i in range(order.size()):
		var rank := _rank(logic, order[i], first, rider)
		if rank < best_rank:
			best_rank = rank
			best = i
	return best


static func _rank(logic, b, first: Array, rider) -> int:
	if not (b is XActor) or not logic.actors.has(b) or not b.is_alive():
		return 9
	if first.has(b) and logic.can_move(b):
		return 0
	if rider != null:
		return 1 if is_same(b, rider) else 2
	return 9


## OTB 条显示用：按 pick_index 逐个取出后的顺序（不改原数组）
static func project(logic, order: Array, ahead := 0) -> Array:
	if not _order_ok(logic) or (spirit_rider(logic) == null and XXmasStockingBattle.first_actors(logic, ahead).is_empty()):
		return order
	var rest := order.duplicate()
	var out := []
	while not rest.is_empty():
		var i := pick_index(logic, rest, ahead)
		out.append(rest[i])
		rest.remove_at(i)
	return out


# ==== 战斗挂点 ====

static func battle_setup(logic) -> void:
	if logic != null and logic.has_meta(META):
		logic.remove_meta(META)


## 回合开始、排顺序之前：雪原冲撞、冬王威压
static func turn_begin(logic) -> Array:
	var logs := []
	if not _logic_ok(logic):
		return logs
	for dog in _wearers(logic, XXmas.ARMOR_MOUNT_DOG):
		if _rule_float(logic, "dog_chance") >= DOG_CHANCE:
			continue
		var foes := XXmasGearBattle._alive_enemies(logic)
		if foes.is_empty():
			break
		var foe: XBattler = XXmasGearBattle._pick_one(logic, foes, "dog_target")
		logs.append({"type": "battle_text", "text": "【雪原冲撞】%s 的雪橇犬飞扑向 %s！" % [dog.display_name(), foe.display_name()]})
		var res := XXmasGearBattle._deal_extra_damage(logic, dog, XXmas.SKILL_SLED_CHARGE, foe, maxf(dog.atk, dog.mat) * DOG_RATE)
		logs.append_array(_hit_logs(logic, res))
		if foe.is_alive() and XXmasGearBattle._try_add_state(foe, STATE_DOG_STUN, logic, 1.0, "dog_stun", dog):
			logs.append({"type": "battle_text", "text": "%s 陷入眩晕！" % foe.display_name()})
	if not _wearers(logic, XXmas.ARMOR_MOUNT_ELK_KING).is_empty():
		var hit := []
		for e in XXmasGearBattle._alive_enemies(logic):
			if _add_pressure(logic, e):
				hit.append(e)
		if not hit.is_empty():
			logs.append({"type": "battle_text", "text": "【冬王威压】敌方全体攻击、魔攻降低！"})
	return logs


## 冬王威压叠一层（满三层不动）；只看状态免疫
static func _add_pressure(logic, e: XBattler) -> bool:
	var cur := pressure_stacks(e)
	if cur >= PRESSURE_MAX:
		return false
	var next_id := int(PRESSURE_STATES[cur])
	if e.traits_set(XBattler.TRAIT_STATE_RESIST).has(next_id) or not XTianqiCombat.foe_lands(logic, logic.actors[0], e, next_id):  # 启封同技能一样看抗性（T1020 返修 1）
		return false
	if cur > 0:
		e.remove_state(int(PRESSURE_STATES[cur - 1]))
	e.add_state(next_id)
	e.param_mark_dirty()
	e.param_refresh()
	return e.is_state_affected(next_id)


static func pressure_stacks(e: XBattler) -> int:
	for i in range(PRESSURE_STATES.size() - 1, -1, -1):
		if e.is_state_affected(int(PRESSURE_STATES[i])):
			return i + 1
	return 0


## 行动开始：开一个新的行动号（鹿角回击每次敌方行动对同一穿戴者只顶一次）
static func begin_action(logic) -> void:
	if not _logic_ok(logic):
		return
	var st := _store(logic)
	st.seq = int(st.seq) + 1
	(st.elk_done as Dictionary).clear()


## T802 R1（P2-1）：强制行动开一次新行动帧（F 卡之影、本卡鹿角各自开新号），返回原来的帧供 forced_end 还原。
## 强制行动可能嵌在常规行动的序列公共事件里（_seq_action_context），还原后外层行动的同目标去重不受影响。
static func forced_begin(logic) -> Dictionary:
	if not _order_ok(logic):  # R2（P3-8）：F 卡之影帧只看西游档＋圣诞装备总开关，单关坐骑不连带
		return {}
	var gst := XXmasGearBattle._store(logic)
	var frame := {"action_seq": int(gst.get("action_seq", 0)), "shadow_done": (gst.shadow_done as Dictionary).duplicate()}
	XXmasGearBattle.begin_action(logic)
	if _logic_ok(logic):  # 鹿角帧归坐骑开关
		var st := _store(logic)
		frame.seq = int(st.seq)
		frame.elk_done = (st.elk_done as Dictionary).duplicate()
		begin_action(logic)
	return frame


## 强制行动收尾：还原进入前的行动帧，取出本次记录（随强制行动的日志一起出，不滞留到下次行动）
static func forced_end(logic, frame: Dictionary) -> Array:
	if not frame.is_empty():
		var gst := XXmasGearBattle._store(logic)
		gst.action_seq = int(frame.action_seq)
		gst.shadow_done = frame.shadow_done
		if frame.has("seq"):
			var st := _store(logic)
			st.seq = int(frame.seq)
			st.elk_done = frame.elk_done
	return take_logs(logic)


## apply 末尾：鹿角回击
static func after_apply(logic, u: XBattler, skill: Dictionary, t: XBattler, r: Dictionary) -> void:
	if not _logic_ok(logic) or not (u is XEnemy) or not (t is XActor) or skill.is_empty():
		return
	if bool(r.get("missed", false)) or bool(r.get("evaded", false)) or not XXmasGearBattle._is_damage_item(skill):
		return
	if float(r.get("hp", 0.0)) <= 0.0 and float(r.get("record_hp", 0.0)) <= 0.0:
		return
	if not t.is_alive() or not u.is_alive() or not logic.actors.has(t) or not XXmasGearBattle.has_gear(t, "armor", XXmas.ARMOR_MOUNT_ELK):
		return
	var st := _store(logic)
	if (st.elk_done as Dictionary).has(t):
		return
	st.elk_done[t] = true
	var logs := [{"type": "battle_text", "text": "【鹿角回击】%s 的圣冬麋鹿昂角反击 %s！" % [t.display_name(), u.display_name()]}]
	var res := XXmasGearBattle._deal_extra_damage(logic, t, XXmas.SKILL_ANTLER_COUNTER, u, maxf(t.atk, t.mat) * ELK_RATE)
	logs.append_array(_hit_logs(logic, res))
	if u.is_alive() and XXmasGearBattle._try_add_state(u, XXmas.STATE_ANTLER_HEAL_DOWN, logic, 1.0, "elk_heal_down", t):
		logs.append({"type": "battle_text", "text": "%s 受治疗大幅降低！" % u.display_name()})
	_push(logic, logs)


## 回合结束（end_turn 末尾）：礼物雨
static func turn_end(logic) -> Array:
	var logs := []
	if not _logic_ok(logic) or _wearers(logic, XXmas.ARMOR_MOUNT_SLEIGH).is_empty():
		return logs
	var pool := []
	for a in logic.actors:
		if a is XActor and a.is_alive() and not XXmasTreeBattle.blocks_heal(a):
			pool.append(a)
	var picked := []
	while picked.size() < GIFT_COUNT and not pool.is_empty():
		var one = XXmasGearBattle._pick_one(logic, pool, "gift_rain")
		pool.erase(one)
		picked.append(one)
	if picked.is_empty():
		return logs
	logs.append({"type": "battle_text", "text": "【礼物雨】雪橇洒下礼雨，%s 获得祝福！" % "、".join(PackedStringArray(picked.map(func(a): return a.display_name())))})
	for a in picked:
		var before: float = a.hp
		var rc: XResourceContext = logic._operation_resources(a)
		rc.gain(a, "hp", maxf(0.0, a.mhp - a.hp))
		rc.gain(a, "mp", maxf(0.0, a.mmp - a.mp))
		rc.gain(a, "tp", maxf(0.0, a.max_tp() - a.tp))
		logic._finish_lifecycle_operation(rc, a)
		a.add_state(XXmas.STATE_GIFT_RAIN_DR)  # 已有就只把回合数刷回 2（MV addState 重置回合），不叠
		a.state_turns[XXmas.STATE_GIFT_RAIN_DR] = GIFT_TURNS
		a.param_mark_dirty()
		a.param_refresh()
		logs.append({"type": "regen", "target": a, "hp": -(a.hp - before), "views": logic.views([a])})
	return logs


# ==== 记录收拢 ====

## F 卡 _deal_extra_damage 的结果 → 画面记录（弹字＋刷新读数，倒下补一条 collapse）
static func _hit_logs(logic, res: Dictionary) -> Array:
	if res.is_empty() or not (res.get("target") is XBattler):
		return []
	var t: XBattler = res.target
	var out := [{"type": "regen", "target": t, "hp": float(res.get("damage", 0.0)), "views": logic.views([t])}]
	if bool(res.get("died", false)):
		out.append({"type": "collapse", "target": t, "views": logic.views([t])})
	return out


## F 卡挂点返回的记录（自定义类型画面不认）转成画面记录；battle_text 原样保留
static func present(logic, entries: Array) -> Array:
	var out := []
	for l in entries:
		if not (l is Dictionary):
			continue
		match str(l.get("type", "")):
			"battle_text", "regen", "collapse":
				out.append(l)
			_:
				if l.get("hit") is Dictionary:
					out.append_array(_hit_logs(logic, l.hit))
				for h in l.get("hits", []):
					if h is Dictionary:
						out.append_array(_hit_logs(logic, h))
				if str(l.type) == "xmas_ginger_revive" and l.get("target") is XBattler:
					out.append({"type": "regen", "target": l.target, "hp": -float(l.get("hp", 0.0)), "views": logic.views([l.target])})
				elif (str(l.type) == "xmas_ginger_heal" or str(l.type) == "xmas_holly_hearth") and l.get("target") is XBattler and float(l.get("heal", 0.0)) > 0.0:
					out.append({"type": "regen", "target": l.target, "hp": -float(l.heal), "views": logic.views([l.target])})  # R1 P3-2：回合末姜饼人、暖炉余温回血也弹绿字
	return out


## F 卡 after_apply 的记录先存着，行动收尾一起出
static func push_gear_logs(logic, entries: Array) -> void:
	if not entries.is_empty() and logic != null:
		_push(logic, present(logic, entries))


## 行动收尾／回合末：取出本卡、F 卡命中记录与平安夜记录
static func take_logs(logic) -> Array:
	var out := []
	if logic != null and logic.has_meta(META):
		var st := _store(logic)
		out = st.logs
		st.logs = []
	out.append_array(XXmasStockingBattle.take_logs(logic))
	return out


static func end_battle(logic) -> void:
	if logic != null and logic.has_meta(META):
		logic.remove_meta(META)
