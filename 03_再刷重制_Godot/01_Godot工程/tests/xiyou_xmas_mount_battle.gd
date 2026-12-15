extends Node
## 【cc·T802】圣诞活动 G 卡专项（XXmasMountBattle／XXmasStockingBattle 与 battle_logic 挂点）：
## 灵影先手（追加次数、插队、骑手死亡与控制、偷袭、双灵影、OTB 条投影）、平安夜（护盾足量、机制即死、全队一次、双袜、99 级先手）、
## 雪原冲撞、鹿角回击、冬王威压（双麋鹿王只算一份、最多三层）、礼物雨（双雪橇只算一份、刷新不叠）、
## 一株莲伤害段走霜木口径、整回合挂点冒烟、开关回退与天启篇零影响。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool, detail = null) -> bool:
	results.append({"name": label, "passed": ok})
	if not ok:
		print("FAIL ", label, " ", JSON.stringify(detail).left(1000))
	return ok


func _slot_of(a: XActor, etype: int) -> int:
	var slots := a.equip_slots()
	for i in slots.size():
		if int(slots[i]) == etype:
			return i
	return -1


func _item(s: XState, kind: String, base_id: int) -> Dictionary:
	var tpl := XGear.template(kind, base_id)
	tpl["base"] = base_id
	tpl["kind"] = kind
	XXmasGear.finalize(s, tpl, {})
	s.register_gear(tpl)
	return tpl


func _wear(s: XState, a: XActor, kind: String, base_id: int) -> bool:
	var it := _item(s, kind, base_id)
	var slot := _slot_of(a, int(it.get("etypeId", 0)))
	if slot < 0:
		return false
	a.equips[slot] = it
	XActor.read_touch()
	a.refresh_passive()
	a.param_mark_dirty()
	a.param_refresh()
	return true


func _strip(a: XActor, etype: int) -> void:
	var slot := _slot_of(a, etype)
	if slot >= 0:
		a.equips[slot] = null
		XActor.read_touch()
		a.refresh_passive()
		a.param_mark_dirty()
		a.param_refresh()


func _enemy(mhp := 1000000.0, rates := {}) -> XEnemy:
	var e := XEnemy.new()
	var traits := []
	for k in rates:
		traits.append({"code": 11, "dataId": int(k), "value": float(rates[k])})
	e.setup_horseman(1, {"id": 1, "name": "测试木桩", "params": [mhp, 100.0, 300.0, 100.0, 300.0, 100.0, 50.0, 100.0],
		"traits": traits, "actions": [], "note": "", "meta": {}, "dropItems": [], "exp": 0, "gold": 0}, false)
	e.hp = mhp
	e.param_mark_dirty()
	e.param_refresh()
	return e


func _battle(seed := 802) -> XBattleLogic:
	var s := XState.new_game(3, 1, [8, 9, 10])
	XState.current = s
	var l := XBattleLogic.new()
	l.setup(2, s, XBattleRandom.create("%016x" % seed))
	l.enemies = [_enemy(), _enemy()]
	l.turn = 1
	return l


func _hp(l: XBattleLogic, u, t, v: float) -> void:
	l._action_resources = l._new_lifecycle_resources()
	l.execute_hp_damage(u, t, v, false)
	l._action_resources = null


func _drain(l: XBattleLogic) -> Array:
	var out := []
	var b := l.next_subject()
	while b != null:
		out.append(b)
		b = l.next_subject()
	return out


func _names(l: XBattleLogic, list: Array) -> Array:
	return list.map(func(b): return ("a%d" % l.actors.find(b)) if b is XActor else ("e%d" % l.enemies.find(b)))


# ==== 1. 表外记录 ====
func _test_records() -> void:
	XState.current = XState.new_game(3, 1, [8])
	_check("rec.dog_stun", int(XDB.rec("States", XXmasMountBattle.STATE_DOG_STUN).get("restriction", 0)) == 4)
	_check("rec.heal_down", XDB.rec("States", XXmas.STATE_ANTLER_HEAL_DOWN).get("traits", []) == [{"code": 23, "dataId": 2, "value": XXmasMountBattle.ELK_HEAL_DOWN}])
	_check("rec.pressure3", not XDB.rec("States", XXmasMountBattle.STATE_PRESSURE_3).is_empty() and not XDB.rec("States", XXmas.STATE_WINTER_PRESSURE).is_empty())
	_check("rec.gift_dr", int(XDB.rec("States", XXmas.STATE_GIFT_RAIN_DR).get("maxTurns", 0)) == 2)
	_check("rec.eve_first", not XDB.rec("States", XXmas.STATE_EVE_FIRST).is_empty())
	_check("rec.skills", str(XDB.rec("Skills", XXmas.SKILL_SLED_CHARGE).get("name", "")) == "雪原冲撞" and str(XDB.rec("Skills", XXmas.SKILL_ANTLER_COUNTER).get("name", "")) == "鹿角回击")


# ==== 2. 灵影先手 ====
func _test_spirit() -> void:
	var l := _battle()
	var a0: XActor = l.actors[0]
	var a1: XActor = l.actors[1]
	var a2: XActor = l.actors[2]
	var e0: XBattler = l.enemies[0]
	var e1: XBattler = l.enemies[1]
	_check("spirit.slot", _wear(l.state, a2, "armor", XXmas.ARMOR_MOUNT_SPIRIT))
	_check("spirit.rider", XXmasMountBattle.spirit_rider(l) == a2)
	# 追加次数：骑手两次连着最先，其余我方次之，敌方最后；各自次数不变
	l.current_order = [e0, a0, e1, a1, a2, a2]
	var proj := XXmasMountBattle.project(l, l.current_order)
	var seq := _drain(l)
	_check("spirit.order", seq == [a2, a2, a0, a1, e0, e1], _names(l, seq))
	_check("spirit.project_same", proj == seq, _names(l, proj))
	# 插队：我方插队照样先于敌方，敌方插到最前面也排在我方后面
	l.current_order = [a2, e0, e1, a0]
	var first := l.next_subject()
	l.current_order.push_front(a1)
	var second := l.next_subject()
	l.current_order.push_front(e1)
	var rest := _drain(l)
	_check("spirit.jump_ally", first == a2 and second == a1)
	_check("spirit.jump_enemy_after_allies", rest == [a0, e1, e0, e1], _names(l, rest))
	# 骑手中途倒下：剩下的回到自然顺序
	l.current_order = [e0, a0, a2, e1, a1]
	var p1 := l.next_subject()
	a2.add_state(1)
	_check("spirit.rider_dead_off", p1 == a2 and a2.is_dead() and XXmasMountBattle.spirit_rider(l) == null)
	var after_dead := _drain(l)
	_check("spirit.rider_dead_natural", after_dead == [e0, a0, e1, a1], _names(l, after_dead))
	a2.remove_state(1)
	a2.hp = a2.mhp
	# 骑手被控：不生效
	a2.add_state(XXmasMountBattle.STATE_DOG_STUN)
	_check("spirit.rider_stunned_off", XXmasMountBattle.pick_index(l, [e0, a0, a2]) == 0 and XXmasMountBattle.spirit_rider(l) == null)
	a2.remove_state(XXmasMountBattle.STATE_DOG_STUN)
	# 双灵影：只算一只（actors 顺序第一位）
	_wear(l.state, a0, "armor", XXmas.ARMOR_MOUNT_SPIRIT)
	l.current_order = [e0, a1, a2, a0]
	var two := _drain(l)
	_check("spirit.double_one_rider", two == [a0, a1, a2, e0], _names(l, two))
	# 开关关：照原队列
	XXmasMountBattle.PREEMPT = false
	l.current_order = [e0, a1, a2, a0]
	var off := _drain(l)
	XXmasMountBattle.PREEMPT = true
	_check("spirit.toggle_off_natural", off == [e0, a1, a2, a0], _names(l, off))
	# 没穿灵影：照原队列
	_strip(a0, 16)
	_strip(a2, 16)
	l.current_order = [e0, a1, a2, a0]
	var none := _drain(l)
	_check("spirit.none_natural", none == [e0, a1, a2, a0], _names(l, none))
	# 偷袭首回合：队列里本来没有我方，灵影不加我方行动
	var ls := _battle(803)
	_wear(ls.state, ls.actors[0], "armor", XXmas.ARMOR_MOUNT_SPIRIT)
	ls.surprise = true
	ls._orders_made = false
	ls.turn = 0
	ls.start_turn()
	var sur := _drain(ls)
	_check("spirit.surprise_no_actor", not sur.is_empty() and sur.filter(func(b): return b is XActor).is_empty(), _names(ls, sur))
	# 正常整回合：排顺序后骑手第一个出手
	ls.surprise = false
	ls.end_turn()
	ls.start_turn()
	var nb := ls.next_subject()
	_check("spirit.real_turn_rider_first", nb == ls.actors[0], _names(ls, [nb]))


# ==== 3. 平安夜 ====
func _test_eve() -> void:
	var l := _battle(810)
	var a0: XActor = l.actors[0]
	var a1: XActor = l.actors[1]
	var a2: XActor = l.actors[2]
	var e0: XBattler = l.enemies[0]
	_check("eve.slot", _wear(l.state, a0, "armor", XXmas.ARMOR_STOCKING))
	a2.hp = 1.0
	var a2_before := a2.hp
	_hp(l, e0, a1, a1.hp + 999999.0)
	_check("eve.saved_one_hp", a1.is_alive() and a1.hp == minf(a1.mhp, 1.0 + floorf(a1.mhp * 0.5)), [a1.hp, a1.mhp])
	_check("eve.used", XXmasStockingBattle.used(l))
	_check("eve.team_heal", a2.hp >= a2_before + floorf(a2.mhp * 0.5) - 1.0, [a2.hp, a2.mhp])
	var logs := XXmasMountBattle.take_logs(l)
	_check("eve.logs", logs.any(func(x): return str(x.get("text", "")).contains("平安夜")))
	_check("eve.no_first_below_99", XXmasStockingBattle.first_actors(l, 1).is_empty())
	_hp(l, e0, a1, a1.hp + 999999.0)
	_check("eve.once_per_battle", a1.is_dead())
	# 护盾足量：不耗次数
	var l2 := _battle(811)
	_wear(l2.state, l2.actors[0], "armor", XXmas.ARMOR_STOCKING)
	var b: XActor = l2.actors[1]
	b.add_shield(1.0e12)
	var hb := b.hp
	_hp(l2, l2.enemies[0], b, hb + 10.0)
	_check("eve.shield_enough_not_used", b.hp == hb and not XXmasStockingBattle.used(l2), [b.hp, hb])
	# 机制即死（直接加死亡状态）不挡
	l2.actors[2].add_state(1)
	_check("eve.mechanism_death_not_blocked", l2.actors[2].is_dead() and not XXmasStockingBattle.used(l2))
	# 没人穿：照常倒下
	var l3 := _battle(812)
	_hp(l3, l3.enemies[0], l3.actors[1], l3.actors[1].hp + 10.0)
	_check("eve.no_stocking_dies", l3.actors[1].is_dead())
	# 双袜：全队仍只一次
	var l4 := _battle(813)
	_wear(l4.state, l4.actors[0], "armor", XXmas.ARMOR_STOCKING)
	_wear(l4.state, l4.actors[1], "armor", XXmas.ARMOR_STOCKING)
	_hp(l4, l4.enemies[0], l4.actors[2], l4.actors[2].hp + 999999.0)
	_hp(l4, l4.enemies[0], l4.actors[3], l4.actors[3].hp + 999999.0)
	_check("eve.double_stocking_once", l4.actors[2].is_alive() and l4.actors[3].is_dead())
	# 99 级：被挡下的人下回合必定先手，排在灵影骑手前面；只管那一回合
	var l5 := _battle(814)
	var w: XActor = l5.actors[0]
	w.change_level(99)
	_wear(l5.state, w, "armor", XXmas.ARMOR_STOCKING)
	_wear(l5.state, l5.actors[2], "armor", XXmas.ARMOR_MOUNT_SPIRIT)
	var saved: XActor = l5.actors[1]
	_hp(l5, l5.enemies[0], saved, saved.hp + 999999.0)
	_check("eve99.marked_next_turn", XXmasStockingBattle.first_actors(l5, 1) == [saved] and XXmasStockingBattle.first_actors(l5).is_empty())
	_check("eve99.state_shown", saved.is_state_affected(XXmas.STATE_EVE_FIRST))
	l5.turn += 1
	l5.current_order = [l5.enemies[0], l5.actors[2], saved]
	var seq := _drain(l5)
	_check("eve99.before_rider", seq == [saved, l5.actors[2], l5.enemies[0]], _names(l5, seq))
	XXmasStockingBattle.turn_end(l5)
	_check("eve99.cleared_after_turn", XXmasStockingBattle.first_actors(l5).is_empty() and not saved.is_state_affected(XXmas.STATE_EVE_FIRST))
	# 关开关：照常倒下
	XXmasStockingBattle.ENABLED = false
	var l6 := _battle(815)
	_wear(l6.state, l6.actors[0], "armor", XXmas.ARMOR_STOCKING)
	_hp(l6, l6.enemies[0], l6.actors[1], l6.actors[1].hp + 10.0)
	XXmasStockingBattle.ENABLED = true
	_check("eve.toggle_off", l6.actors[1].is_dead())


# ==== 4. 四只坐骑 ====
func _test_mounts() -> void:
	# 雪原冲撞：掷中就扑一只敌人、扣血、撞晕（撞晕的这回合排不进）
	var l := _battle(820)
	_wear(l.state, l.actors[0], "armor", XXmas.ARMOR_MOUNT_DOG)
	var hit := false
	for i in range(40):
		var hp0: float = l.enemies[0].hp + l.enemies[1].hp
		var logs := XXmasMountBattle.turn_begin(l)
		if not logs.is_empty():
			var stunned: Array = l.enemies.filter(func(e): return e.is_state_affected(XXmasMountBattle.STATE_DOG_STUN))
			hit = l.enemies[0].hp + l.enemies[1].hp < hp0 and stunned.size() == 1
			l.current_order = l.enemies.duplicate()
			l._clear_unable()
			_check("dog.stunned_out_of_order", not l.current_order.has(stunned[0]) if not stunned.is_empty() else false)
			_check("dog.logs_present", logs.any(func(x): return str(x.get("type", "")) == "regen"))
			break
	_check("dog.charge", hit)
	# 鹿角回击：被敌人伤害行动打中就顶回去，受治疗降低；同一次行动只顶一次
	var l2 := _battle(821)
	var elk: XActor = l2.actors[0]
	elk.change_level(99)  # 血厚一点，两下普攻都打不倒
	elk.recover_all()
	_wear(l2.state, elk, "armor", XXmas.ARMOR_MOUNT_ELK)
	var foe: XBattler = l2.enemies[0]
	var atk := {"id": 1, "damage": {"type": 1, "elementId": -1, "formula": "1"}}
	XXmasMountBattle.begin_action(l2)
	var f0: float = foe.hp
	XXmasMountBattle.after_apply(l2, foe, atk, elk, {"hp": 100.0, "record_hp": 100.0})
	var f1: float = foe.hp
	XXmasMountBattle.after_apply(l2, foe, atk, elk, {"hp": 100.0, "record_hp": 100.0})
	_check("elk.counter", f1 < f0 and foe.is_state_affected(XXmas.STATE_ANTLER_HEAL_DOWN), [f0, f1])
	_check("elk.heal_down", absf(foe.rec - XXmasMountBattle.ELK_HEAL_DOWN) < 1e-6, foe.rec)
	_check("elk.once_per_action", foe.hp == f1)
	XXmasMountBattle.begin_action(l2)
	XXmasMountBattle.after_apply(l2, foe, atk, elk, {"hp": 0.0, "record_hp": 0.0, "missed": true})
	_check("elk.miss_no_counter", foe.hp == f1)
	XXmasMountBattle.after_apply(l2, l2.actors[1], atk, elk, {"hp": 100.0})
	_check("elk.ally_no_counter", foe.hp == f1)
	_check("elk.logs", XXmasMountBattle.take_logs(l2).any(func(x): return str(x.get("text", "")).contains("鹿角回击")))
	# 冬王威压：两人穿也只叠一层／回合，最多三层，攻击、魔攻各 −10%／层
	var l3 := _battle(822)
	_wear(l3.state, l3.actors[0], "armor", XXmas.ARMOR_MOUNT_ELK_KING)
	_wear(l3.state, l3.actors[1], "armor", XXmas.ARMOR_MOUNT_ELK_KING)
	var en: XBattler = l3.enemies[0]
	var atk0 := en.atk
	XXmasMountBattle.turn_begin(l3)
	_check("king.double_one_stack", XXmasMountBattle.pressure_stacks(en) == 1)
	for i in range(4):
		XXmasMountBattle.turn_begin(l3)
	_check("king.cap3", XXmasMountBattle.pressure_stacks(en) == 3 and en.is_state_affected(XXmasMountBattle.STATE_PRESSURE_3) and not en.is_state_affected(XXmas.STATE_WINTER_PRESSURE))
	_check("king.atk_down", absf(en.atk / atk0 - 0.7) < 0.02, [atk0, en.atk])
	# 礼物雨：两人穿也只两名，回满三项，承伤减半两回合，再被祝福只刷新
	var l4 := _battle(823)
	_wear(l4.state, l4.actors[0], "armor", XXmas.ARMOR_MOUNT_SLEIGH)
	_wear(l4.state, l4.actors[1], "armor", XXmas.ARMOR_MOUNT_SLEIGH)
	for a in l4.actors:
		a.hp = 1.0
		a.mp = 0.0
		a.tp = 0.0
	XXmasMountBattle.turn_end(l4)
	var blessed: Array = l4.actors.filter(func(a): return a.is_state_affected(XXmas.STATE_GIFT_RAIN_DR))
	_check("gift.two_only", blessed.size() == 2, blessed.size())
	_check("gift.full", blessed.all(func(a): return a.hp == a.mhp and a.mp == a.mmp and a.tp == a.max_tp()))
	_check("gift.dr_half", blessed.all(func(a): return absf(a.pdr - XXmasMountBattle.GIFT_DR * 1.0) < 0.5 and a.pdr < 1.0))
	var b0: XActor = blessed[0]
	b0.state_turns[XXmas.STATE_GIFT_RAIN_DR] = 1
	for i in range(6):
		XXmasMountBattle.turn_end(l4)
		if int(b0.state_turns.get(XXmas.STATE_GIFT_RAIN_DR, 0)) == 2:
			break
	_check("gift.refresh_no_stack", int(b0.state_turns.get(XXmas.STATE_GIFT_RAIN_DR, 0)) == 2 and b0.state_ids.count(XXmas.STATE_GIFT_RAIN_DR) == 1)


# ==== 5. 一株莲伤害段走霜木口径 ====
func _test_lotus() -> void:
	var l := _battle(830)
	var a: XActor = l.actors[0]
	var lotus := XDB.rec("Skills", 7303)
	var stump := _enemy(1000000.0, {6: 0.0, 3: 1.0})
	_check("lotus.plain_nature_immune", absf(l._lotus_rate(a, lotus, stump, 6) - 0.0) < 1e-6)
	_check("lotus.tree_slot", _wear(l.state, a, "weapon", XXmas.WEAPON_TREE))
	_check("lotus.tree_assimilated_ice", absf(l._lotus_rate(a, lotus, stump, 6) - 1.0) < 1e-6, l._lotus_rate(a, lotus, stump, 6))
	var half := _enemy(1000000.0, {6: 0.5, 3: 0.8})
	_check("lotus.tree_pierce", absf(l._lotus_rate(a, lotus, half, 6) - (1.0 - 0.2 * 0.7)) < 1e-6, l._lotus_rate(a, lotus, half, 6))


# ==== 6. 整回合挂点冒烟（全挂上跑三回合） ====
func _test_full_turns() -> void:
	var l := _battle(840)
	_wear(l.state, l.actors[0], "armor", XXmas.ARMOR_MOUNT_SPIRIT)
	_wear(l.state, l.actors[1], "armor", XXmas.ARMOR_MOUNT_SLEIGH)
	_wear(l.state, l.actors[2], "armor", XXmas.ARMOR_STOCKING)
	_wear(l.state, l.actors[3], "armor", XXmas.ARMOR_MOUNT_ELK_KING)
	var acted := 0
	var first_ok := true
	for t in range(3):
		l.start_turn()
		l.take_turn_start_logs()
		var first := true
		var b := l.next_subject()
		while b != null:
			if first and b != l.actors[0] and l.can_move(l.actors[0]):
				first_ok = false
			first = false
			var d := l.decide(b)
			l.act(b, d[0], d[1])
			acted += 1
			if l.is_over():
				break
			b = l.next_subject()
		l.end_turn()
		if l.is_over():
			break
	_check("full.ran", acted > 0, acted)
	_check("full.rider_first_each_turn", first_ok)
	_check("full.pressure_applied", XXmasMountBattle.pressure_stacks(l.enemies[0]) >= 1 or l.enemies[0].is_dead())
	l.end_battle(0)
	_check("full.end_clears", not l.has_meta(XXmasMountBattle.META) and not l.has_meta(XXmasStockingBattle.META))


# ==== 7. 天启篇零影响 ====
func _test_tianqi_zero() -> void:
	var tq := Kit.new_game()
	XState.current = tq
	var l := XBattleLogic.new()
	l.setup(2, tq, XBattleRandom.create("%016x" % 850))
	l.enemies = [_enemy(), _enemy()]
	var a0: XActor = l.actors[0]
	l.current_order = [l.enemies[0], a0]
	_check("tq.no_rider", XXmasMountBattle.spirit_rider(l) == null and XXmasMountBattle.pick_index(l, l.current_order) == 0)
	_check("tq.project_same", XXmasMountBattle.project(l, l.current_order) == l.current_order)
	_check("tq.turn_hooks_empty", XXmasMountBattle.turn_begin(l).is_empty() and XXmasMountBattle.turn_end(l).is_empty())
	_check("tq.guard_passthrough", XXmasStockingBattle.lethal_guard(l, a0, a0.hp + 5.0) == a0.hp + 5.0)
	_check("tq.no_meta", not l.has_meta(XXmasMountBattle.META) and not l.has_meta(XXmasStockingBattle.META))


# ==== 8. R1 返修 P2-1：强制行动开新行动帧、记录随强制行动出 ====
func _count_text(logs: Array, key: String) -> int:
	return logs.filter(func(x): return x is Dictionary and str(x.get("text", "")).contains(key)).size()


func _multi_hit(n: int) -> Dictionary:
	var sk := XDB.rec("Skills", 1).duplicate(true)
	sk["repeats"] = n
	sk["hitType"] = 0  # 必中，免得闪避让段数不稳
	return sk


func _test_r1_forced() -> void:
	var l := _battle(860)
	var a: XActor = l.actors[0]
	_wear(l.state, a, "armor", XXmas.ARMOR_SHADOW)
	var e: XBattler = l.enemies[0]
	var multi := _multi_hit(3)
	# 还没进过常规行动（action_seq 0）就来三段强制行动：之影只追一段，记录随强制行动返回、不滞留
	var f1 := l._forced_run(a, multi, e, null)
	_check("r1.forced_first_shadow_once", _count_text(f1, "圣诞老人之影") == 1, _count_text(f1, "圣诞老人之影"))
	_check("r1.forced_logs_not_leaked", XXmasMountBattle.take_logs(l).is_empty())
	# 常规行动触发之影后，紧接同人同目标的强制行动：强制行动自己还能追一段
	var n1 := l.act(a, multi, e)
	_check("r1.normal_shadow_once", _count_text(n1, "圣诞老人之影") == 1, _count_text(n1, "圣诞老人之影"))
	var f2 := l._forced_run(a, multi, e, null)
	_check("r1.forced_after_normal_shadow", _count_text(f2, "圣诞老人之影") == 1, _count_text(f2, "圣诞老人之影"))
	# 强制行动嵌在常规行动里：退出时还原外层行动帧（外层同目标去重不被清掉）
	var gst := XXmasGearBattle._store(l)
	XXmasGearBattle.begin_action(l)
	var outer_seq := int(gst.action_seq)
	gst.shadow_done["outer"] = true
	var fr := XXmasMountBattle.forced_begin(l)
	var inner_seq := int(gst.action_seq)
	XXmasMountBattle.forced_end(l, fr)
	_check("r1.nested_restores_outer", inner_seq != outer_seq and int(gst.action_seq) == outer_seq and (gst.shadow_done as Dictionary).has("outer"))
	# 鹿角回击：敌人常规普攻顶一次后，紧接敌方强制普攻再打中同一人也顶一次
	var l2 := _battle(861)
	var elk: XActor = l2.actors[0]
	elk.change_level(99)  # 血厚一点，两下普攻都打不倒
	elk.recover_all()
	_wear(l2.state, elk, "armor", XXmas.ARMOR_MOUNT_ELK)
	var foe: XBattler = l2.enemies[0]
	var hit := XDB.foe_skill(1).duplicate(true)
	hit["hitType"] = 0
	var n2 := l2.act(foe, hit, elk)
	_check("r1.elk_normal", _count_text(n2, "鹿角回击") == 1, _count_text(n2, "鹿角回击"))
	var f3 := l2._forced_run(foe, hit, elk, null)
	_check("r1.elk_forced_after_normal", _count_text(f3, "鹿角回击") == 1, _count_text(f3, "鹿角回击"))
	_check("r1.elk_logs_not_leaked", XXmasMountBattle.take_logs(l2).is_empty())


# ==== 9. R1 返修 P2-2：回合初姜饼人先于古树挂人、雪原冲撞断枝当场放人 ====
func _top_state() -> XState:
	var s := XState.new_game_blank()
	XState.current = s
	for id in [1, 2, 3, 4, 5]:
		if not s.party.has(id):
			s.add_actor(id)
	s.init_battle_slots()
	for i in 5:
		s.set_battle_slot(i, [1, 2, 3, 4, 5][i])
	for m in s.members():
		m.recover_all()
	s.difficulty = 6
	return s


func _top(seed: int) -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(XXmasTrial.troop_id("top", 0), _top_state(), XBattleRandom.create("%016x" % seed))
	return lg


func _test_r1_turn_order() -> void:
	# 姜饼人：两人队一人倒下待复活，下回合开始先站起来，古树再挂人——不会先报「全队都被挂上了」
	var lg := _top(870)
	for m in lg.actors.slice(2):
		m.hp = 0.0
		lg._die(m)
	var g: XActor = lg.actors[1]
	g.change_level(60)  # 姜饼人 50 级才穿得上
	var worn := _wear(lg.state, g, "armor", XXmas.ARMOR_GINGERBREAD)
	g.hp = 0.0
	lg._die(g)
	var pend := (XXmasGearBattle._store(lg).ginger_pending as Dictionary).has(g)
	lg.turn = 1
	lg.start_turn()
	var logs := lg.take_turn_start_logs()
	_check("r1.ginger_before_tree_revived", g.is_alive(), [worn, pend, g.is_dead(), lg.turn, XXmas.is_xiyou_save(lg.state)])
	_check("r1.ginger_before_tree_no_wipe_text", _count_text(logs, "全队都被挂上") == 0 and not lg.is_lost())
	lg.end_battle(2)
	# 雪原冲撞：打断挂人的冻枝，被挂队员当回合就能动（R2：扫一批种子，凡是冲撞断了上回合那根冻枝的，都要排进本回合 current_order）
	var seen := 0
	var bad := []
	for sd in range(2000, 2040):
		var r := _dog_breaks(sd, 5)
		if r.is_empty():
			continue
		seen += 1
		if not r.freed or not r.in_cur:
			bad.append([sd, r])
	_check("r1.dog_breaks_branch_seen", seen > 0, seen)
	_check("r2.dog_breaks_branch_in_current", bad.is_empty(), bad)
	# 2 人队：第 2 回合两人都挂上、雪原冲撞断了第 1 回合那根冻枝——救下的人本回合能出手、不判败北
	var seen2 := 0
	var bad2 := []
	for sd in range(2000, 2040):
		var r2 := _dog_breaks(sd, 2)
		if r2.is_empty():
			continue
		seen2 += 1
		if not r2.freed or not r2.in_cur or r2.lost:
			bad2.append([sd, r2])
	_check("r2.two_dog_seen", seen2 > 0, seen2)
	_check("r2.two_dog_in_current", bad2.is_empty(), bad2)


## 树顶战：第 1 回合挂一人、冻枝剩 1 血，一名没挂的队员穿雪原冲撞；第 2 回合开始冲撞把那根冻枝打断时返回结果（没打断返回空）
func _dog_breaks(sd: int, size: int) -> Dictionary:
	var t := _top(sd)
	for m in t.actors.slice(size):
		m.hp = 0.0
		t._die(m)
	t.start_turn()
	t.take_turn_start_logs()
	var b := XXmasTreeBattle.bindings(t)
	if b.size() != 1:
		t.end_battle(2)
		return {}
	var br = b.keys()[0]
	var hung: XActor = b[br]
	br.hp = 1.0
	for m in t.actors.slice(0, size):
		if m != hung:
			_wear(t.state, m, "armor", XXmas.ARMOR_MOUNT_DOG)
	t.end_turn()
	var prev_next: bool = t.next_order.has(hung)
	t.start_turn()
	t.take_turn_start_logs()
	var out := {}
	if br.is_dead():
		out = {"freed": not hung.state_ids.has(XXmas.STATE_TREE_FROZEN) and not XXmasTreeBattle.is_hung(t, hung),
			"in_cur": t.current_order.has(hung), "prev_next": prev_next, "lost": t.is_lost()}
	t.end_battle(2)
	return out


## R2（P3-8）：单关坐骑开关时，强制行动照样开 F 卡之影的新帧（鹿角帧不动）
func _test_r2_forced_mount_off() -> void:
	var l := _battle(892)
	var gst := XXmasGearBattle._store(l)
	XXmasGearBattle.begin_action(l)
	var outer := int(gst.action_seq)
	XXmasMountBattle.ENABLED = false
	var frame := XXmasMountBattle.forced_begin(l)
	var inner := int(gst.action_seq)
	XXmasMountBattle.forced_end(l, frame)
	XXmasMountBattle.ENABLED = true
	_check("r2.forced_mount_off_shadow_frame", not frame.is_empty() and not frame.has("seq") and inner == outer + 1 and int(gst.action_seq) == outer, [frame.keys(), outer, inner, gst.action_seq])
	l.end_battle(2)


## R2：普通西游战，穿姜饼人的队员第 1 回合被敌人打倒，第 2 回合开始复活——本回合就能出手
func _test_r2_ginger_revive_acts() -> void:
	var l := _battle(890)
	var g: XActor = l.actors[0]
	g.change_level(60)
	var worn := _wear(l.state, g, "armor", XXmas.ARMOR_GINGERBREAD)
	l.start_turn()
	l.take_turn_start_logs()
	var before := l._movable_snapshot()
	_hp(l, l.enemies[0], g, g.hp + 999999.0)
	l._sync_orders(before, true)
	_check("r2.ginger_killed", worn and g.is_dead() and not l.current_order.has(g) and not l.next_order.has(g), [worn, g.is_dead()])
	l.current_order.clear()
	l.end_turn()
	_check("r2.ginger_pending", XXmasGearBattle.ginger_revive_pending(l, g))
	l.start_turn()
	l.take_turn_start_logs()
	_check("r2.ginger_revived", g.is_alive(), g.hp)
	_check("r2.ginger_revived_in_current", l.current_order.has(g), _names(l, l.current_order))
	_check("r2.ginger_revived_in_next", l.next_order.has(g), _names(l, l.next_order))
	var seq := _drain(l)
	_check("r2.ginger_revived_acts", seq.has(g), _names(l, seq))
	l.end_battle(2)
	# 对照：不是圣诞机制、在回合初挂点之前就站起来的（这里直接起身模拟原版其他复活），照原版沿用上回合顺序，不补排
	var l2 := _battle(891)
	var h: XActor = l2.actors[1]
	l2.start_turn()
	l2.take_turn_start_logs()
	var before2 := l2._movable_snapshot()
	_hp(l2, l2.enemies[0], h, h.hp + 999999.0)
	l2._sync_orders(before2, true)
	l2.current_order.clear()
	l2.end_turn()
	h.remove_state(XXmasGearBattle.DEATH_STATE)
	h.hp = 1.0
	l2.start_turn()
	l2.take_turn_start_logs()
	_check("r2.non_xmas_revive_unchanged", not l2.current_order.has(h), _names(l2, l2.current_order))
	l2.end_battle(2)


# ==== 10. R1 返修 P3：坐骑开关不连带平安夜先手、双袜取最高等级、回合末回血弹字 ====
func _test_r1_p3() -> void:
	# P3-1 单关坐骑：99 级平安夜下回合先手照常
	XXmasMountBattle.ENABLED = false
	var l := _battle(880)
	var w: XActor = l.actors[0]
	w.change_level(99)
	_wear(l.state, w, "armor", XXmas.ARMOR_STOCKING)
	var saved: XActor = l.actors[1]
	_hp(l, l.enemies[0], saved, saved.hp + 999999.0)
	l.turn += 1
	l.current_order = [l.enemies[0], saved]
	var seq := _drain(l)
	XXmasMountBattle.ENABLED = true
	_check("r1.mount_off_eve_first_kept", seq == [saved, l.enemies[0]], _names(l, seq))
	# P3-3 一人 50 级、一人 99 级都穿红袜：按 99 级那位算先手
	var l2 := _battle(881)
	l2.actors[0].change_level(50)
	l2.actors[1].change_level(99)
	_wear(l2.state, l2.actors[0], "armor", XXmas.ARMOR_STOCKING)
	_wear(l2.state, l2.actors[1], "armor", XXmas.ARMOR_STOCKING)
	var s2: XActor = l2.actors[2]
	_hp(l2, l2.enemies[0], s2, s2.hp + 999999.0)
	_check("r1.double_stocking_highest_level", s2.is_alive() and XXmasStockingBattle.first_actors(l2, 1) == [s2])
	# P3-2 姜饼人、暖炉余温的回合末回血转成 regen 弹字
	var tgt: XActor = l2.actors[3]
	var out := XXmasMountBattle.present(l2, [
		{"type": "xmas_ginger_heal", "user": tgt, "target": tgt, "heal": 120.0},
		{"type": "xmas_holly_hearth", "user": tgt, "target": tgt, "heal": 80.0},
		{"type": "xmas_ginger_heal", "user": tgt, "target": tgt, "heal": 0.0},
	])
	var regens := out.filter(func(x): return str(x.get("type", "")) == "regen")
	_check("r1.turn_end_heal_regen", regens.size() == 2 and float(regens[0].hp) == -120.0 and float(regens[1].hp) == -80.0, regens.size())


func _run() -> void:
	XXmas.ENABLED = true
	XXmasGear.ENABLED = true
	XXmasGearBattle.ENABLED = true
	XXmasMountBattle.ENABLED = true
	XXmasStockingBattle.ENABLED = true
	XXmas.reset_clock_overrides()
	_test_records()
	_test_spirit()
	_test_eve()
	_test_mounts()
	_test_lotus()
	_test_full_turns()
	_test_tianqi_zero()
	_test_r1_forced()
	_test_r1_turn_order()
	_test_r1_p3()
	_test_r2_ginger_revive_acts()
	_test_r2_forced_mount_off()
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
