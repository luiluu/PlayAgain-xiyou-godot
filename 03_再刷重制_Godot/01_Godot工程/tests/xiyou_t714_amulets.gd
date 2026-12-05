extends Node
## 【小A·未经审查】T714 西游档智识护符显示与狗屎护符降伤修复专项（Kyo 12-05 事项 136）：
## 1) 智识的演算（4975→状态 1450 智识1）：
##    - MP 门槛 149,999（0 段）／150,000（1 段）／300,000（2 段）／1,800,000（10 段上限）；
##    - 单段暴击、非暴击、捌（10230）两次主击、必中技能（hitType=0）排除、击杀后停止、护盾过盾数；
##    - 数值不动（与 FIX_ERUDITION_1450=false 同随机流实际掉血逐点一致）；
##    - 主击暴击弹字保留（r.critical / r.shown.hp）、追加弹字只出一次（r.extra，started_popups 无重复）、
##      连击总伤（XComboCounter.hit_value -> combo.total）与独立伤害统计（r.record_hp -> XDamageRecord）均计入主击＋追加且与无盾木桩掉血一致，
##      连击次数仍按主技能命中计；宿傩看破（当轮上限 2）与追斩（10236）照常触发。
## 2) 神秘的构史（4977→状态 1443～1448）：
##    - 1444（结算 ×0.5）保留；1446 暴击时该次 HP 伤害 ×1/3、非暴击不变；1448 正 HP 伤害 ×1/3（floor）；
##    - 覆盖单项、三负项叠加、穿护符开战全六项叠加、正三项不受影响、暴击与非暴击，不再转负或给目标回血；
##    - 元素吸收（负属性有效度）、HP 回复（type=3）、MP 伤害（type=2）等非正 HP 伤害结算不受影响；
##    - 兼容防线 XDamage.FIX_CONFIRM_NEG_CLAMP：即使关掉 1446/1448 改写，确认阶段新出现的负值在进固定减伤前钳到 0，仍保留吸收与治疗；
##    - 物品说明：原表与装备实例备注不动，显示层（XHelpCard／XGearQuery／XMapTransferScene）按西游档与开关动态取新／旧诡秘说明；
##      验证 gain_gear → to_dict → JSON → from_dict 后关开关，实例与模板说明一致。
## 3) 只动西游档：天启篇与无存档静态参照下全部开关守卫不生效、说明与计算零改动；回退开关与 XCanglong.original_data() 可完整还原。
const TestEnv = preload("res://tests/xiyou_test_env.gd")

const SUKUNA := 172
const SK_KAI := 10229      # 解（物理单体可暴击）
const SK_HACHI := 10230    # 捌（物理单体两次主击：impact + slash）
const SK_CHASE := 10236    # 追斩·斩击
const TROOP_DUMMY := 70    # 木桩Ⅰ（不可击杀，用于高血量对照）
const TROOP_KILLABLE := 2  # 普通可击杀敌群（用于击杀后停止）
const ARMOR_ERUDITION := 4975
const ARMOR_MYSTERY := 4977

var results := []
var _owned_nodes: Array[Node] = []


class ControlledStream extends XRandomStream:
	var crit_roll := 0.50
	var state_roll := 0.50
	var start_state_roll := 0.50
	var black_flash_roll := 0.99

	func _take(kind: String, reason: String, _event_key: String):
		draws += 1
		if kind != "float":
			return 2147483648
		match reason:
			"critical":
				return crit_roll
			"black_flash":
				return black_flash_roll
			"state_effect":
				return state_roll
			"start_state":
				return start_state_roll
			"hit":
				return 0.0
			"evade":
				return 0.99
		return 0.5

	func next_index_mod(n: int, reason: String, event_key := "") -> int:
		next_uint(reason, event_key)
		return n / 2 if n > 0 else 0

	func next_int_inclusive(lo: int, hi: int, reason: String, event_key := "") -> int:
		next_uint(reason, event_key)
		return lo + (hi - lo + 1) / 2


class CustomEnemy extends XEnemy:
	var custom_elem := {}

	func element_rate(e: int) -> float:
		return float(custom_elem[e]) if custom_elem.has(e) else super(e)


func check(tag: String, ok: bool, detail = null) -> void:
	results.append({"name": tag, "passed": ok})
	if not ok:
		print("FAIL ", tag, " ", JSON.stringify(detail).left(800))


func _ready() -> void:
	TestEnv.isolate("xiyou_t714_amulets")
	_run.call_deferred()


func _new_xiyou_state() -> XState:
	var s := XState.new_game(int(XDB.plugin("Vitsuno_Difficulty").get("Init Difficulty ID", 2)), 1, [8])
	XState.current = s
	s.actor_max_level = 99
	s.switches[2494] = true
	s.party.clear()
	s.battle_slots.clear()
	s.actor_advance[SUKUNA] = 0
	for id in [SUKUNA, 1]:
		s.actor(id).change_level_mv(55)
	s.add_actor(SUKUNA)
	s.add_actor(1)
	XSukuna.sync(s.actor(SUKUNA))
	return s


func _equip_amulet(a: XActor, armor_id: int) -> Dictionary:
	var item := XGear.template("armor", armor_id)
	var slots := a.equip_slots()
	var idx := slots.find(int(item.get("etypeId", 12)))
	if a.equips.size() < slots.size():
		a.equips.resize(slots.size())
	if idx >= 0:
		a.equips[idx] = item
	else:
		a.equips.append(item)
	a.param_mark_dirty()
	a.param_refresh()
	return item


func _set_actor_mmp(a: XActor, target_mmp: float) -> void:
	var cur := float(a.mmp)
	a.add_param(1, target_mmp - cur)
	a.param_mark_dirty()
	a.param_refresh()
	a.recover_all()


func _setup_battle(s: XState, crit_roll := 0.50, state_roll := 0.50, start_state_roll := 0.50, dummy_hp := 1e12, troop_id := TROOP_DUMMY) -> Dictionary:
	var stream := ControlledStream.new()
	stream.crit_roll = crit_roll
	stream.state_roll = state_roll
	stream.start_state_roll = start_state_roll
	stream.domain = "rule"
	var rand := XBattleRandom.create("0000000000000714")
	rand.rule = stream
	var logic := XBattleLogic.new()
	logic.setup(troop_id, s, rand)
	for e in logic.enemies:
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] = dummy_hp
		p[1] = maxf(float(p[1]), 100000.0)
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.hp = dummy_hp
		e.mp = float(p[1])
	for b in logic.actors:
		b.param_mark_dirty()
		b.param_refresh()
		b.recover_all()
		b.tp = 100.0
	var combo := XComboCounter.new()
	var rec := XDamageRecord.new()
	rec.setup(s.battle_slots, logic.actors.size())
	_owned_nodes.append(combo)
	_owned_nodes.append(rec)
	return {"logic": logic, "stream": stream, "actor": s.actor(SUKUNA), "ally": s.actor(1), "enemy": logic.enemies[0], "combo": combo, "record": rec}


func _feed_ui(logs: Array, combo: XComboCounter, rec: XDamageRecord) -> Dictionary:
	var popups := []
	var hits := []
	for l in logs:
		if not (l is Dictionary) or str(l.get("type", "")) != "hit":
			continue
		hits.append(l)
		var hit: bool = not (bool(l.get("missed", false)) or bool(l.get("evaded", false)))
		combo.applied(l.user, l.target, hit, int(l.skill.get("damage", {}).get("type", 0)), XComboCounter.hit_value(l))
		if hit:
			rec.record(l.user, l.target, float(l.get("record_hp", l.hp)))
		var started: Array = l.get("started_popups", [])
		var split: int = int(l.get("started_split", started.size()))
		for p in started.slice(0, split):
			if bool(p.get("hpAffected", false)):
				popups.append({"hp": float(p.hpDamage), "critical": false, "src": "started_pre"})
		for v in l.get("extra", []):
			popups.append({"hp": float(v), "critical": false, "src": "extra"})
		var shown: Dictionary = l.get("shown", {"hp": l.hp, "mp": l.mp, "tp": l.get("tp", 0.0)})
		var q: Array = l.get("popupQueue", [])
		var mid: Array = q.slice(split, q.size() - (started.size() - split))
		if not bool(l.get("element_immune", false)) and (float(shown.hp) != 0.0 or l.has("popup_hp") or mid.any(func(row): return bool(row.get("hpAffected", false)))):
			popups.append({"hp": float(l.get("popup_hp", shown.hp)), "critical": bool(l.get("critical", false)), "src": "main"})
		for p in started.slice(split):
			if bool(p.get("hpAffected", false)):
				popups.append({"hp": float(p.hpDamage), "critical": false, "src": "started_post"})
	var popup_sum := 0.0
	for p in popups:
		popup_sum += float(p.hp)
	return {"hits": hits, "popups": popups, "popup_sum": popup_sum}


func _sum_array(arr: Array) -> float:
	var s := 0.0
	for v in arr:
		s += float(v)
	return s


func _run() -> void:
	var was_erudition := XStateEffects.FIX_ERUDITION_1450
	var was_mystery := XStateEffects.FIX_MYSTERY_1446_1448
	var was_clamp := XDamage.FIX_CONFIRM_NEG_CLAMP
	XStateEffects.FIX_ERUDITION_1450 = true
	XStateEffects.FIX_MYSTERY_1446_1448 = true
	XDamage.FIX_CONFIRM_NEG_CLAMP = true

	_test_erudition_thresholds_and_parity()
	_test_erudition_crit_hachi_and_sukuna()
	_test_erudition_certain_death_and_shield()
	_test_mystery_individual_and_stacked()
	_test_mystery_non_damage_and_clamp()
	_test_mystery_description_and_help_card()
	_test_xiyou_only_and_revert()

	XStateEffects.FIX_ERUDITION_1450 = was_erudition
	XStateEffects.FIX_MYSTERY_1446_1448 = was_mystery
	XDamage.FIX_CONFIRM_NEG_CLAMP = was_clamp
	XState.current = null
	for n in _owned_nodes:
		if is_instance_valid(n):
			n.free()
	_owned_nodes.clear()

	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size(), "results": results}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ==============================================================================
# 1. 智识的演算（4975→状态 1450）
# ==============================================================================

func _test_erudition_thresholds_and_parity() -> void:
	# 1a) 149,999 MP：低于第一道门槛，不追加
	var s0 := _new_xiyou_state()
	_equip_amulet(s0.actor(SUKUNA), ARMOR_ERUDITION)
	_set_actor_mmp(s0.actor(SUKUNA), 149999.0)
	var b0 := _setup_battle(s0, 0.01, 0.50)
	var hp0: float = b0.enemy.hp
	var r0: Dictionary = b0.logic.apply(b0.actor, XDB.rec("Skills", SK_KAI), b0.enemy)
	var ui0 := _feed_ui([r0], b0.combo, b0.record)
	var loss0: float = hp0 - b0.enemy.hp
	check("erudition.mp_149999_no_extra", not r0.has("extra") and not r0.has("combo_hp") and bool(r0.critical)
		and loss0 > 0.0 and is_equal_approx(loss0, float(r0.hp)) and is_equal_approx(loss0, float(b0.combo.total))
		and is_equal_approx(loss0, b0.record.total()) and is_equal_approx(loss0, float(ui0.popup_sum))
		and ui0.popups.size() == 1 and bool(ui0.popups[0].critical),
		[loss0, r0.hp, b0.combo.total, b0.record.total(), ui0.popups])

	# 1b) 150,000 MP：恰 1 段追加
	var s1 := _new_xiyou_state()
	_equip_amulet(s1.actor(SUKUNA), ARMOR_ERUDITION)
	_set_actor_mmp(s1.actor(SUKUNA), 150000.0)
	var b1 := _setup_battle(s1, 0.50, 0.50)
	var hp1: float = b1.enemy.hp
	var r1: Dictionary = b1.logic.apply(b1.actor, XDB.rec("Skills", SK_KAI), b1.enemy)
	var ui1 := _feed_ui([r1], b1.combo, b1.record)
	var loss1: float = hp1 - b1.enemy.hp
	check("erudition.mp_150000_one_extra", r1.get("extra", []).size() == 1 and b1.combo.hits == 1
		and not bool(r1.critical) and r1.get("started_popups", []).is_empty()
		and is_equal_approx(loss1, float(r1.hp) + _sum_array(r1.extra))
		and is_equal_approx(loss1, float(b1.combo.total))
		and is_equal_approx(loss1, b1.record.total())
		and is_equal_approx(loss1, float(ui1.popup_sum))
		and ui1.popups.size() == 2,
		[loss1, r1.hp, r1.get("extra", []), b1.combo.total, b1.record.total(), ui1.popups])

	# 1c) 300,000 MP：2 段追加＋暴击＋与回退开关数值完全一致（数值不动）
	var s2 := _new_xiyou_state()
	_equip_amulet(s2.actor(SUKUNA), ARMOR_ERUDITION)
	_set_actor_mmp(s2.actor(SUKUNA), 300000.0)
	var b2 := _setup_battle(s2, 0.01, 0.25)
	var hp2: float = b2.enemy.hp
	var r2: Dictionary = b2.logic.apply(b2.actor, XDB.rec("Skills", SK_KAI), b2.enemy)
	var ui2 := _feed_ui([r2], b2.combo, b2.record)
	var loss2: float = hp2 - b2.enemy.hp

	XStateEffects.FIX_ERUDITION_1450 = false
	var s2_orig := _new_xiyou_state()
	_equip_amulet(s2_orig.actor(SUKUNA), ARMOR_ERUDITION)
	_set_actor_mmp(s2_orig.actor(SUKUNA), 300000.0)
	var b2_orig := _setup_battle(s2_orig, 0.01, 0.25)
	var hp2_orig: float = b2_orig.enemy.hp
	var r2_orig: Dictionary = b2_orig.logic.apply(b2_orig.actor, XDB.rec("Skills", SK_KAI), b2_orig.enemy)
	var loss2_orig: float = hp2_orig - b2_orig.enemy.hp
	XStateEffects.FIX_ERUDITION_1450 = true

	var main_pops2: Array = ui2.popups.filter(func(p): return p.src == "main")
	var extra_pops2: Array = ui2.popups.filter(func(p): return p.src == "extra")
	check("erudition.mp_300000_parity_and_crit_display",
		is_equal_approx(loss2, loss2_orig) and float(r2_orig.hp) == 0.0
		and r2.get("extra", []).size() == 2 and bool(r2.critical) and bool(r2.result.critical)
		and is_equal_approx(float(r2.shown.hp), float(r2.hp)) and float(r2.hp) > 0.0
		and r2.get("started_popups", []).is_empty()
		and main_pops2.size() == 1 and bool(main_pops2[0].critical)
		and extra_pops2.size() == 2 and extra_pops2.all(func(p): return not bool(p.critical))
		and is_equal_approx(loss2, float(ui2.popup_sum))
		and is_equal_approx(loss2, float(b2.combo.total))
		and is_equal_approx(loss2, b2.record.total())
		and b2.combo.hits == 1,
		[loss2, loss2_orig, r2.hp, r2.get("extra", []), b2.combo.total, b2.record.total(), ui2.popups])

	# 1d) 1,800,000 MP：10 段上限（floor(1800000/150000)=12 → 上限 10）
	var s10 := _new_xiyou_state()
	_equip_amulet(s10.actor(SUKUNA), ARMOR_ERUDITION)
	_set_actor_mmp(s10.actor(SUKUNA), 1800000.0)
	var b10 := _setup_battle(s10, 0.50, 0.50)
	var hp10: float = b10.enemy.hp
	var r10: Dictionary = b10.logic.apply(b10.actor, XDB.rec("Skills", SK_KAI), b10.enemy)
	var ui10 := _feed_ui([r10], b10.combo, b10.record)
	var loss10: float = hp10 - b10.enemy.hp
	check("erudition.cap_10_hits", r10.get("extra", []).size() == 10
		and is_equal_approx(loss10, float(r10.hp) + _sum_array(r10.extra))
		and is_equal_approx(loss10, float(b10.combo.total))
		and is_equal_approx(loss10, b10.record.total())
		and is_equal_approx(loss10, float(ui10.popup_sum))
		and ui10.popups.size() == 11 and b10.combo.hits == 1,
		[r10.get("extra", []).size(), loss10, b10.combo.total, b10.record.total(), ui10.popups.size()])


func _test_erudition_crit_hachi_and_sukuna() -> void:
	# 2a) 宿傩 313,459 MP：四次「解」+ 一次「捌」，验证暴击弹字、捌两次主击、看破与追斩照常
	var s := _new_xiyou_state()
	_equip_amulet(s.actor(SUKUNA), ARMOR_ERUDITION)
	_set_actor_mmp(s.actor(SUKUNA), 313459.0)
	var b := _setup_battle(s, 0.01, 0.50)
	var hp_start: float = b.enemy.hp
	var all_logs := []
	var saw_chase := false
	for _cast in 4:
		var logs: Array = b.logic.act(b.actor, XDB.rec("Skills", SK_KAI), b.enemy)
		all_logs.append_array(logs)
		for l in logs:
			if l is Dictionary and str(l.get("type", "")) == "hit" and int(l.skill.get("id", 0)) == SK_CHASE:
				saw_chase = true
	var layers_after_4 := int(XSukuna.target_data(b.enemy).layers)
	var ui_kai := _feed_ui(all_logs, b.combo, b.record)
	var loss_kai: float = hp_start - b.enemy.hp
	check("erudition.sukuna_kanpo_and_chase", saw_chase and layers_after_4 == 2
		and is_equal_approx(loss_kai, float(b.combo.total))
		and is_equal_approx(loss_kai, b.record.total())
		and is_equal_approx(loss_kai, float(ui_kai.popup_sum))
		and b.combo.hits == ui_kai.hits.size(),
		[saw_chase, layers_after_4, loss_kai, b.combo.total, b.record.total(), ui_kai.popup_sum, b.combo.hits, ui_kai.hits.size()])

	# 2b) 捌（10230）两次主击（impact + slash），用新战斗单测捌两次暴击
	var sh := _new_xiyou_state()
	_equip_amulet(sh.actor(SUKUNA), ARMOR_ERUDITION)
	_set_actor_mmp(sh.actor(SUKUNA), 313459.0)
	var bh := _setup_battle(sh, 0.01, 0.50)
	var hph: float = bh.enemy.hp
	var logs_h: Array = bh.logic.act(bh.actor, XDB.rec("Skills", SK_HACHI), bh.enemy)
	var hachi_hits: Array = logs_h.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and int(l.skill.get("id", 0)) == SK_HACHI)
	var ui_h := _feed_ui(logs_h, bh.combo, bh.record)
	var loss_h: float = hph - bh.enemy.hp
	var crit_mains: Array = ui_h.popups.filter(func(p): return p.src == "main" and bool(p.critical))
	check("erudition.hachi_two_crit_main_hits", hachi_hits.size() == 2
		and hachi_hits.all(func(h): return bool(h.critical) and h.get("extra", []).size() == 2 and float(h.shown.hp) > 0.0)
		and crit_mains.size() == ui_h.hits.size()
		and is_equal_approx(loss_h, float(bh.combo.total))
		and is_equal_approx(loss_h, bh.record.total())
		and is_equal_approx(loss_h, float(ui_h.popup_sum))
		and bh.combo.hits == ui_h.hits.size(),
		[hachi_hits.size(), crit_mains.size(), loss_h, bh.combo.total, bh.record.total(), ui_h.popup_sum])


func _test_erudition_certain_death_and_shield() -> void:
	# 3a) 必中技能（hitType=0）排除
	var s := _new_xiyou_state()
	_equip_amulet(s.actor(SUKUNA), ARMOR_ERUDITION)
	_set_actor_mmp(s.actor(SUKUNA), 300000.0)
	var b := _setup_battle(s, 0.50, 0.50)
	var certain_sk: Dictionary = XDB.rec("Skills", SK_KAI).duplicate(true)
	certain_sk.hitType = 0
	var hp0: float = b.enemy.hp
	var rc: Dictionary = b.logic.apply(b.actor, certain_sk, b.enemy)
	check("erudition.certain_hit_excluded", not rc.has("extra") and not rc.has("combo_hp")
		and is_equal_approx(hp0 - b.enemy.hp, float(rc.hp)),
		[rc.has("extra"), hp0 - b.enemy.hp, rc.hp])

	# 3b) 击杀后立即停止（750,000 MP 可追 5 段；用可击杀普通敌群，设血量＝主击×2.5 → 第 2 段追加击杀后停，共 2 段追加）
	var sd := _new_xiyou_state()
	_equip_amulet(sd.actor(SUKUNA), ARMOR_ERUDITION)
	_set_actor_mmp(sd.actor(SUKUNA), 750000.0)
	var bd_probe := _setup_battle(sd, 0.50, 0.50, 0.50, 1e12, TROOP_KILLABLE)
	var r_probe: Dictionary = bd_probe.logic.apply(bd_probe.actor, XDB.rec("Skills", SK_KAI), bd_probe.enemy)
	var main_dmg := float(r_probe.hp)

	var sd2 := _new_xiyou_state()
	_equip_amulet(sd2.actor(SUKUNA), ARMOR_ERUDITION)
	_set_actor_mmp(sd2.actor(SUKUNA), 750000.0)
	var bd2 := _setup_battle(sd2, 0.50, 0.50, 0.50, floorf(main_dmg * 2.5), TROOP_KILLABLE)
	var rd: Dictionary = bd2.logic.apply(bd2.actor, XDB.rec("Skills", SK_KAI), bd2.enemy)
	check("erudition.stop_on_kill", rd.get("extra", []).size() == 2 and bool(rd.died) and bd2.enemy.is_dead()
		and (rd.get("added", []) as Array).has(1) and is_equal_approx(float(rd.hp), main_dmg),
		[rd.get("extra", []).size(), rd.died, bd2.enemy.hp, rd.get("added", [])])

	# 3c) 护盾吸收：每段记录过盾后的数字（先量木桩Ⅰ的 1 段主击伤害）
	var ss_probe := _new_xiyou_state()
	_equip_amulet(ss_probe.actor(SUKUNA), ARMOR_ERUDITION)
	_set_actor_mmp(ss_probe.actor(SUKUNA), 300000.0)
	var bs_probe := _setup_battle(ss_probe, 0.50, 0.50)
	var dummy_main_dmg := float(bs_probe.logic.apply(bs_probe.actor, XDB.rec("Skills", SK_KAI), bs_probe.enemy).hp)

	var ss := _new_xiyou_state()
	_equip_amulet(ss.actor(SUKUNA), ARMOR_ERUDITION)
	_set_actor_mmp(ss.actor(SUKUNA), 300000.0)
	var bs := _setup_battle(ss, 0.50, 0.50)
	# 给木桩加 1.5×dummy_main_dmg 护盾：主击全部被护盾吃光（剩余 0.5×），第 1 段追加破盾减半，第 2 段全吃
	var sh_amt := floorf(dummy_main_dmg * 1.5)
	bs.enemy.add_shield(sh_amt)
	var hps: float = bs.enemy.hp
	var rs: Dictionary = bs.logic.apply(bs.actor, XDB.rec("Skills", SK_KAI), bs.enemy)
	var uis := _feed_ui([rs], bs.combo, bs.record)
	var loss_s: float = hps - bs.enemy.hp
	check("erudition.shield_post_absorb_recorded", float(rs.hp) == 0.0 and rs.get("extra", []).size() == 2
		and float(rs.extra[0]) > 0.0 and float(rs.extra[0]) < dummy_main_dmg
		and is_equal_approx(float(rs.extra[1]), dummy_main_dmg)
		and is_equal_approx(loss_s, float(rs.extra[0]) + float(rs.extra[1]))
		and is_equal_approx(loss_s, float(bs.combo.total))
		and is_equal_approx(loss_s, bs.record.total())
		and is_equal_approx(loss_s, float(uis.popup_sum)),
		[rs.hp, rs.get("extra", []), loss_s, bs.combo.total, bs.record.total(), uis.popup_sum])


# ==============================================================================
# 2. 神秘的构史（4977→状态 1443～1448）
# ==============================================================================

func _run_mystery_case(states_to_add: Array, crit_roll: float, equip_4977 := false, start_roll := 0.0) -> Dictionary:
	var s := _new_xiyou_state()
	var a := s.actor(SUKUNA)
	if equip_4977:
		_equip_amulet(a, ARMOR_MYSTERY)
	var b := _setup_battle(s, crit_roll, 0.50, start_roll)
	for sid in states_to_add:
		if not a.is_state_affected(int(sid)):
			b.logic._state_add(a, int(sid))
	a.effect_lists.clear()
	a.effect_snapshot_valid = false
	var hp0: float = b.enemy.hp
	var r: Dictionary = b.logic.apply(a, XDB.rec("Skills", SK_KAI), b.enemy)
	return {"r": r, "loss": hp0 - b.enemy.hp, "enemy_hp": b.enemy.hp, "actor": a, "ally": b.ally, "logic": b.logic, "enemy": b.enemy}


func _test_mystery_individual_and_stacked() -> void:
	# 基线（无状态，非暴击与暴击）
	var base_nc := _run_mystery_case([], 0.50)
	var base_cr := _run_mystery_case([], 0.01)
	var v_nc: float = float(base_nc.loss)
	var v_cr: float = float(base_cr.loss)
	check("mystery.baseline_valid", v_nc > 0.0 and v_cr > v_nc and not bool(base_nc.r.critical) and bool(base_cr.r.critical), [v_nc, v_cr])

	# 单项 1444（结算 ×0.5 保留）
	var s1444_nc := _run_mystery_case([1444], 0.50)
	var s1444_cr := _run_mystery_case([1444], 0.01)
	check("mystery.single_1444_kept",
		is_equal_approx(float(s1444_nc.loss), floorf(v_nc * 0.5))
		and is_equal_approx(float(s1444_cr.loss), floorf(v_cr * 0.5)),
		[s1444_nc.loss, floorf(v_nc * 0.5), s1444_cr.loss, floorf(v_cr * 0.5)])

	# 单项 1446（仅暴击时该次 HP 伤害 ×1/3）
	var s1446_nc := _run_mystery_case([1446], 0.50)
	var s1446_cr := _run_mystery_case([1446], 0.01)
	check("mystery.single_1446_crit_only_third",
		is_equal_approx(float(s1446_nc.loss), v_nc)
		and is_equal_approx(float(s1446_cr.loss), floorf(v_cr / 3.0))
		and float(s1446_cr.loss) > 0.0,
		[s1446_nc.loss, v_nc, s1446_cr.loss, floorf(v_cr / 3.0)])

	# 单项 1448（正 HP 伤害 ×1/3，暴击与非暴击都生效）
	var s1448_nc := _run_mystery_case([1448], 0.50)
	var s1448_cr := _run_mystery_case([1448], 0.01)
	check("mystery.single_1448_positive_third",
		is_equal_approx(float(s1448_nc.loss), floorf(v_nc / 3.0))
		and is_equal_approx(float(s1448_cr.loss), floorf(v_cr / 3.0))
		and float(s1448_nc.loss) > 0.0 and float(s1448_cr.loss) > 0.0,
		[s1448_nc.loss, floorf(v_nc / 3.0), s1448_cr.loss, floorf(v_cr / 3.0)])

	# 三负项叠加（1444 + 1446 + 1448）：非暴击 ×0.5×1/3，暴击 ×0.5×1/3×1/3，均为正伤害不回血
	var neg3_nc := _run_mystery_case([1444, 1446, 1448], 0.50)
	var neg3_cr := _run_mystery_case([1444, 1446, 1448], 0.01)
	var exp_neg3_nc := floorf(floorf(v_nc * 0.5) / 3.0)
	var exp_neg3_cr := floorf(floorf(floorf(v_cr * 0.5) / 3.0) / 3.0)
	check("mystery.stack_three_negatives",
		is_equal_approx(float(neg3_nc.loss), exp_neg3_nc) and float(neg3_nc.loss) > 0.0
		and is_equal_approx(float(neg3_cr.loss), exp_neg3_cr) and float(neg3_cr.loss) > 0.0,
		[neg3_nc.loss, exp_neg3_nc, neg3_cr.loss, exp_neg3_cr])

	# 三正项叠加（1443 + 1445 + 1447）：原正向增益完全不变
	var pos3_nc := _run_mystery_case([1443, 1445, 1447], 0.50)
	var pos3_cr := _run_mystery_case([1443, 1445, 1447], 0.01)
	var p1_nc := floorf(v_nc * 1.5)
	var exp_pos3_nc := p1_nc + ceilf(p1_nc * 3.0)
	var p1_cr := floorf(v_cr * 1.5)
	var p2_cr := p1_cr + ceilf(p1_cr * 3.0)
	var exp_pos3_cr := p2_cr + ceilf(p2_cr * 3.0)
	check("mystery.positive_three_unchanged",
		is_equal_approx(float(pos3_nc.loss), exp_pos3_nc)
		and is_equal_approx(float(pos3_cr.loss), exp_pos3_cr),
		[pos3_nc.loss, exp_pos3_nc, pos3_cr.loss, exp_pos3_cr])

	# 穿戴 4977 开战自然挂齐六项（start_state_roll=0.0 < 30% & 50%），我方全员挂齐六项，非暴击与暴击均为正伤害不回血
	var eq_base_nc := _run_mystery_case([], 0.50, true, 0.99)
	var eq_base_cr := _run_mystery_case([], 0.01, true, 0.99)
	var ev_nc := float(eq_base_nc.loss)
	var ev_cr := float(eq_base_cr.loss)
	var all6_nc := _run_mystery_case([], 0.50, true, 0.0)
	var all6_cr := _run_mystery_case([], 0.01, true, 0.0)
	var has_all6 := true
	for sid in [1443, 1444, 1445, 1446, 1447, 1448]:
		if not all6_nc.actor.is_state_affected(sid) or not all6_nc.ally.is_state_affected(sid):
			has_all6 = false
	var a1_nc := floorf(floorf(ev_nc * 1.5) * 0.5)
	var exp_all6_nc := floorf((a1_nc + ceilf(a1_nc * 3.0)) / 3.0)
	var a1_cr := floorf(floorf(ev_cr * 1.5) * 0.5)
	var a2_cr := floorf((a1_cr + ceilf(a1_cr * 3.0)) / 3.0)
	var exp_all6_cr := floorf((a2_cr + ceilf(a2_cr * 3.0)) / 3.0)
	check("mystery.equip_4977_all6_stacked", has_all6
		and is_equal_approx(float(all6_nc.loss), exp_all6_nc) and float(all6_nc.loss) > 0.0
		and is_equal_approx(float(all6_cr.loss), exp_all6_cr) and float(all6_cr.loss) > 0.0,
		[has_all6, all6_nc.loss, exp_all6_nc, all6_cr.loss, exp_all6_cr])


func _test_mystery_non_damage_and_clamp() -> void:
	# 4a) 元素吸收（负属性有效度）不受诡秘影响，照常给吸收目标回血
	var s := _new_xiyou_state()
	var b := _setup_battle(s, 0.01, 0.50)
	var fire_sk: Dictionary = XDB.rec("Skills", SK_KAI).duplicate(true)
	fire_sk.damage = fire_sk.damage.duplicate(true)
	fire_sk.damage.elementId = 2  # 火焰
	var ce := CustomEnemy.new()
	ce.setup(b.enemy.enemy_id, 3, 100.0)
	ce.zq_ref = b.enemy.zq_ref.duplicate(true)
	ce.custom_elem = {2: -1.0}
	ce.param_mark_dirty()
	ce.param_refresh()
	ce.hp = 5e11
	b.logic.enemies[0] = ce
	var r_abs_base: Dictionary = b.logic.apply(b.actor, fire_sk, ce)
	var heal_base: float = ce.hp - 5e11
	ce.hp = 5e11
	for sid in [1443, 1444, 1445, 1446, 1447, 1448]:
		b.logic._state_add(b.actor, sid)
	b.actor.effect_lists.clear()
	b.actor.effect_snapshot_valid = false
	var r_abs_m: Dictionary = b.logic.apply(b.actor, fire_sk, ce)
	var heal_m: float = ce.hp - 5e11
	check("mystery.absorption_unaffected", heal_base > 0.0 and is_equal_approx(heal_m, heal_base)
		and float(r_abs_m.hp) < 0.0 and is_equal_approx(float(r_abs_m.hp), float(r_abs_base.hp)),
		[heal_base, heal_m, r_abs_base.hp, r_abs_m.hp])

	# 4b) HP 治疗技能（技能 8 治愈，damage.type=3）不受诡秘影响
	var heal_sk: Dictionary = XDB.rec("Skills", 8).duplicate(true)
	heal_sk.damage = heal_sk.damage.duplicate(true)
	heal_sk.damage.critical = true
	var sh := _new_xiyou_state()
	var bh := _setup_battle(sh, 0.01, 0.50)
	bh.ally.hp = 1.0
	var rh_base: Dictionary = bh.logic.apply(bh.actor, heal_sk, bh.ally)
	var gain_base: float = bh.ally.hp - 1.0
	bh.ally.hp = 1.0
	for sid in [1443, 1444, 1445, 1446, 1447, 1448]:
		bh.logic._state_add(bh.actor, sid)
	bh.actor.effect_lists.clear()
	bh.actor.effect_snapshot_valid = false
	var rh_m: Dictionary = bh.logic.apply(bh.actor, heal_sk, bh.ally)
	var gain_m: float = bh.ally.hp - 1.0
	check("mystery.healing_unaffected", gain_base > 0.0 and is_equal_approx(gain_m, gain_base)
		and is_equal_approx(float(rh_m.hp), float(rh_base.hp)),
		[gain_base, gain_m, rh_base.hp, rh_m.hp])

	# 4c) MP 伤害技能（damage.type=2，借用技能 8 纯公式）不受诡秘影响
	var mp_sk: Dictionary = XDB.rec("Skills", 8).duplicate(true)
	mp_sk.scope = 1
	mp_sk.damage = mp_sk.damage.duplicate(true)
	mp_sk.damage.type = 2
	mp_sk.damage.critical = true
	var sm := _new_xiyou_state()
	var bm := _setup_battle(sm, 0.01, 0.50)
	var mp0: float = bm.enemy.mp
	var rm_base: Dictionary = bm.logic.apply(bm.actor, mp_sk, bm.enemy)
	bm.enemy.mp = mp0
	for sid in [1444, 1446, 1448]:
		bm.logic._state_add(bm.actor, sid)
	bm.actor.effect_lists.clear()
	bm.actor.effect_snapshot_valid = false
	var rm_m: Dictionary = bm.logic.apply(bm.actor, mp_sk, bm.enemy)
	check("mystery.mp_damage_unaffected", float(rm_base.mp) > 0.0 and is_equal_approx(float(rm_m.mp), float(rm_base.mp)),
		[rm_base.mp, rm_m.mp])

	# 4d) 兼容保护 XDamage.FIX_CONFIRM_NEG_CLAMP：关掉 1446/1448 改写时，旧 -3.0 算出的负确认值钳到 0 不给木桩回血；
	#     同时吸收仍照常回血；再关 FIX_CONFIRM_NEG_CLAMP 才回退到原负伤回血。
	XStateEffects.FIX_MYSTERY_1446_1448 = false
	XDamage.FIX_CONFIRM_NEG_CLAMP = true
	var clamped := _run_mystery_case([1448], 0.50)
	check("mystery.confirm_neg_clamp_zero", float(clamped.loss) == 0.0 and float(clamped.r.hp) == 0.0 and not bool(clamped.r.critical),
		[clamped.loss, clamped.r.hp, clamped.r.critical])
	# 吸收不受 clamp 影响
	var sa := _new_xiyou_state()
	var ba := _setup_battle(sa, 0.01, 0.50)
	var cea := CustomEnemy.new()
	cea.setup(ba.enemy.enemy_id, 3, 100.0)
	cea.zq_ref = ba.enemy.zq_ref.duplicate(true)
	cea.custom_elem = {2: -1.0}
	cea.param_mark_dirty()
	cea.param_refresh()
	cea.hp = 5e11
	ba.logic.enemies[0] = cea
	ba.logic._state_add(ba.actor, 1448)
	ba.actor.effect_lists.clear()
	ba.actor.effect_snapshot_valid = false
	ba.logic.apply(ba.actor, fire_sk, cea)
	check("mystery.clamp_keeps_absorption", cea.hp > 5e11, [cea.hp])

	XDamage.FIX_CONFIRM_NEG_CLAMP = false
	var raw_neg := _run_mystery_case([1448], 0.50)
	check("mystery.full_rollback_reproduces_negative", float(raw_neg.loss) < 0.0, [raw_neg.loss])

	XStateEffects.FIX_MYSTERY_1446_1448 = true
	XDamage.FIX_CONFIRM_NEG_CLAMP = true


func _mystery_line_from_rows(rows: Array) -> String:
	var re := RegEx.create_from_string("(?i)\\\\(?:lock|col|rgb)\\[\\d+\\]")
	for r in rows:
		var t := re.sub(XHelpCard.plain(str(r[0])), "", true)
		if t.contains("特效:诡秘") or t.contains("特效：诡秘"):
			return t.replace("特效：", "特效:")
	return ""


func _mystery_line_from_query(rec: Dictionary) -> String:
	for r in rec.get("rows", []):
		var t := str(r.get("text", ""))
		if t.contains("特效:诡秘"):
			return t
	return ""


func _test_mystery_description_and_help_card() -> void:
	var s := _new_xiyou_state()
	XStateEffects.FIX_MYSTERY_1446_1448 = true
	XDB.XIYOU_REC_FAST = true
	var rec_fast := XDB.rec("Armors", ARMOR_MYSTERY)
	XDB.XIYOU_REC_FAST = false
	var rec_slow := XDB.rec("Armors", ARMOR_MYSTERY)
	XDB.XIYOU_REC_FAST = true
	var raw_note := str(rec_fast.get("note", ""))
	var tpl_card_on := _mystery_line_from_rows(XHelpCard.content(rec_fast, "armor"))
	var tpl_detail_on := _mystery_line_from_rows(XHelpCard.detail_rows(rec_fast, 460.0))
	var tpl_query_on := _mystery_line_from_query(XGearQuery.record(rec_fast))
	var tpl_traits_on := "\n".join(XMapTransferScene.fixed_traits(rec_fast))
	check("mystery.desc_db_unmodified_and_view_on", is_same(rec_fast, rec_slow)
		and raw_note.contains(XStateEffects.MYSTERY_OLD_TEXT)
		and not raw_note.contains(XStateEffects.MYSTERY_NEW_TEXT)
		and tpl_card_on == XStateEffects.MYSTERY_NEW_TEXT
		and tpl_detail_on == XStateEffects.MYSTERY_NEW_TEXT
		and tpl_query_on == XStateEffects.MYSTERY_NEW_TEXT
		and tpl_traits_on.contains(XStateEffects.MYSTERY_NEW_TEXT),
		[is_same(rec_fast, rec_slow), tpl_card_on, tpl_detail_on, tpl_query_on])

	# R1 P2-1 回退回归：开开关时 gain_gear 不把改写后的备注写进实例；
	# 经 to_dict → JSON → from_dict 读档后关开关，实例与模板在各显示层说明完全一致。
	s.gain_gear("armor", ARMOR_MYSTERY, 1)
	var gained := {}
	for g in s.gear:
		if str(g.get("kind", "")) == "armor" and int(g.get("base", 0)) == ARMOR_MYSTERY:
			gained = g
			break
	var gained_note_orig := str(gained.get("note", "")).contains(XStateEffects.MYSTERY_OLD_TEXT) \
		and not str(gained.get("note", "")).contains(XStateEffects.MYSTERY_NEW_TEXT)
	var saved_json := JSON.stringify(s.to_dict())
	var loaded := XState.from_dict(JSON.parse_string(saved_json))
	XState.current = loaded
	var loaded_inst := {}
	for g in loaded.gear:
		if str(g.get("kind", "")) == "armor" and int(g.get("base", 0)) == ARMOR_MYSTERY:
			loaded_inst = g
			break
	var loaded_note_orig := str(loaded_inst.get("note", "")).contains(XStateEffects.MYSTERY_OLD_TEXT) \
		and not str(loaded_inst.get("note", "")).contains(XStateEffects.MYSTERY_NEW_TEXT)
	var loaded_card_on := _mystery_line_from_rows(XHelpCard.content(loaded_inst, "armor"))
	var loaded_detail_on := _mystery_line_from_rows(XHelpCard.detail_rows(loaded_inst, 460.0))
	var loaded_query_on := _mystery_line_from_query(XGearQuery.record(loaded_inst))

	XStateEffects.FIX_MYSTERY_1446_1448 = false
	var tpl_off := XDB.rec("Armors", ARMOR_MYSTERY)
	var tpl_card_off := _mystery_line_from_rows(XHelpCard.content(tpl_off, "armor"))
	var tpl_detail_off := _mystery_line_from_rows(XHelpCard.detail_rows(tpl_off, 460.0))
	var tpl_query_off := _mystery_line_from_query(XGearQuery.record(tpl_off))
	var inst_card_off := _mystery_line_from_rows(XHelpCard.content(loaded_inst, "armor"))
	var inst_detail_off := _mystery_line_from_rows(XHelpCard.detail_rows(loaded_inst, 460.0))
	var inst_query_off := _mystery_line_from_query(XGearQuery.record(loaded_inst))
	var inst_traits_off := "\n".join(XMapTransferScene.fixed_traits(loaded_inst))
	check("mystery.desc_gain_gear_save_load_rollback",
		gained_note_orig and loaded_note_orig
		and loaded_card_on == XStateEffects.MYSTERY_NEW_TEXT
		and loaded_detail_on == XStateEffects.MYSTERY_NEW_TEXT
		and loaded_query_on == XStateEffects.MYSTERY_NEW_TEXT
		and tpl_card_off == XStateEffects.MYSTERY_OLD_TEXT
		and inst_card_off == tpl_card_off
		and inst_detail_off == tpl_detail_off
		and inst_query_off == tpl_query_off
		and not inst_card_off.contains("*1/3")
		and inst_traits_off.contains(XStateEffects.MYSTERY_OLD_TEXT),
		[gained_note_orig, loaded_note_orig, loaded_card_on, inst_card_off, tpl_card_off, inst_detail_off, inst_query_off])
	XStateEffects.FIX_MYSTERY_1446_1448 = true

	# 模拟老西游档已保存的旧文案 4977 实例，经 XHelpCard 与 XGearQuery 显示新说明且不改写实例本身；
	# 以及若已有实例带新文案，关开关时显示层亦还原旧说明。
	var old_inst := XGear.template("armor", ARMOR_MYSTERY)
	var old_has_old := str(old_inst.get("note", "")).contains(XStateEffects.MYSTERY_OLD_TEXT)
	var card_line := _mystery_line_from_rows(XHelpCard.content(old_inst, "armor"))
	var detail_line := _mystery_line_from_rows(XHelpCard.detail_rows(old_inst, 460.0))
	var query_line := _mystery_line_from_query(XGearQuery.record(old_inst))
	var old_still_unmutated := str(old_inst.get("note", "")).contains(XStateEffects.MYSTERY_OLD_TEXT) \
		and not str(old_inst.get("note", "")).contains(XStateEffects.MYSTERY_NEW_TEXT)
	var baked_legacy := old_inst.duplicate(true)
	baked_legacy.note = str(baked_legacy.note).replace(XStateEffects.MYSTERY_OLD_TEXT, XStateEffects.MYSTERY_NEW_TEXT)
	XStateEffects.FIX_MYSTERY_1446_1448 = false
	var legacy_off := _mystery_line_from_rows(XHelpCard.content(baked_legacy, "armor"))
	XStateEffects.FIX_MYSTERY_1446_1448 = true
	check("mystery.desc_old_instance_help_card", old_has_old and old_still_unmutated
		and card_line == XStateEffects.MYSTERY_NEW_TEXT
		and detail_line == XStateEffects.MYSTERY_NEW_TEXT
		and query_line == XStateEffects.MYSTERY_NEW_TEXT
		and legacy_off == XStateEffects.MYSTERY_OLD_TEXT,
		[old_has_old, old_still_unmutated, card_line, detail_line, query_line, legacy_off])


# ==============================================================================
# 3. 只动西游档（天启篇与无存档零改动＋original_data 回退）
# ==============================================================================

func _test_xiyou_only_and_revert() -> void:
	# 天启篇存档下守卫全关，4977 说明与 1446/1448/1450 零改动
	var tq := XState.new_game_blank()
	tq.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "zhengdao", "lineup": [1]}
	XState.current = tq
	var tq_rec := XDB.rec("Armors", ARMOR_MYSTERY)
	var tq_note := str(tq_rec.get("note", ""))
	var tq_card := _mystery_line_from_rows(XHelpCard.content(tq_rec, "armor"))
	var st1448 := XDB.rec("States", 1448)
	var a_tq := tq.actor(1)
	var e_tq := XEnemy.new()
	e_tq.setup(XDB.rec("Troops", TROOP_DUMMY).members[0].enemyId, 3, 100.0)
	var tq_confirm := XStateEffects.run_one("confirm", a_tq, st1448, {"attacker": a_tq, "defender": e_tq,
		"item": XDB.rec("Skills", SK_KAI), "value": 100.0, "critical": false, "execute": false})
	check("xiyou_only.tianqi_untouched", not XStateEffects.erudition_1450_active()
		and not XStateEffects.mystery_1446_1448_active()
		and tq_note.contains(XStateEffects.MYSTERY_OLD_TEXT)
		and tq_card == XStateEffects.MYSTERY_OLD_TEXT
		and is_equal_approx(tq_confirm, -200.0),
		[XStateEffects.erudition_1450_active(), XStateEffects.mystery_1446_1448_active(), tq_card, tq_confirm])

	# 无存档静态参照下守卫全关
	XState.current = null
	var null_rec := XDB.rec("Armors", ARMOR_MYSTERY)
	var null_note := str(null_rec.get("note", ""))
	var null_card := _mystery_line_from_rows(XHelpCard.content(null_rec, "armor"))
	check("xiyou_only.null_state_untouched", not XStateEffects.erudition_1450_active()
		and not XStateEffects.mystery_1446_1448_active()
		and null_note.contains(XStateEffects.MYSTERY_OLD_TEXT)
		and null_card == XStateEffects.MYSTERY_OLD_TEXT,
		[null_note.contains(XStateEffects.MYSTERY_OLD_TEXT), null_card])

	# XCanglong.original_data() 一并关闭 T714 三个开关
	var was_er := XStateEffects.FIX_ERUDITION_1450
	var was_my := XStateEffects.FIX_MYSTERY_1446_1448
	var was_cl := XDamage.FIX_CONFIRM_NEG_CLAMP
	XCanglong.original_data()
	check("xiyou_only.original_data_disables", not XStateEffects.FIX_ERUDITION_1450
		and not XStateEffects.FIX_MYSTERY_1446_1448 and not XDamage.FIX_CONFIRM_NEG_CLAMP,
		[XStateEffects.FIX_ERUDITION_1450, XStateEffects.FIX_MYSTERY_1446_1448, XDamage.FIX_CONFIRM_NEG_CLAMP])
	XStateEffects.FIX_ERUDITION_1450 = was_er
	XStateEffects.FIX_MYSTERY_1446_1448 = was_my
	XDamage.FIX_CONFIRM_NEG_CLAMP = was_cl
