extends Node
## 【小A·T766】165 李逍遥多段攻击合批／免快照／弹字限量 96／紧凑演出＋天启篇专武普攻替换对照专项：
## 1. 西游档常规血量（无专武 times=1、戮仙剑 times=4、轩辕剑 times=4、叠连击 times=8/12/20）：
##    四开关全开 vs 全关，逐敌 HP/MP/TP/死活/状态、record_hp 总和、连击总段数与总伤、行动后 RNG 位置按位一致。
## 2. 西游档超 2^53 大血量（1e16、1e20 木桩）：逐敌 HP 与 record_hp 按位一致。
## 3. 西游档击杀判定（首段击杀、半路击杀、精确击杀、IMMORTAL 统一倒下、无 IMMORTAL 中途致死）：逐位一致。
## 4. 西游档守卫退回逐段（原生护盾、护盾账本、异化敌人、轮回困难 1460 附伤、攻击附加状态、受伤解除状态、吸血、自动复活 2560）：
##    不误合批、实际伤害与状态完全一致；轮回困难 1460 与主弹字共用每目标 96 上限。
## 5. 奈叶共享击杀（队友 108 奈叶在场时合批击杀照常给成长）。
## 6. 多回合轨迹（连续 3 回合含再动）：ON vs OFF 完全一致。
## 7. 弹字上限 96（times=4 全弹 44、times=12 限 96、POPUP_CAP=false 恢复 132）与四开关独立回退自证。
## 8. 天启篇：戮仙剑 78／轩辕剑 92 普攻正确替换为 10753（白晶晶穿肠 1620 替换为 10720），开关回退为 9926；
##    天启篇 10753（times=2/4）与 9926（times=1）COMPACT_SEQ 开 vs 关逐位一致。
## 9. XBattleStream 逐段流：西游档 9926（times=4）与天启篇 10753（times=2）流式 vs 同步一致、mismatches == 0。
## 10. R1 核查反例回归：
##     - P1 狂妄首领分段（盛名、首领分段、扬名倍率、后续段物攻、总伤害、击杀账逐段 vs 开关全开完全一致，含队友贡献）
##     - P2-1 公共事件检查点（每次 _invoke 预约公共事件时原序列 vs 紧凑序列均 31 次检查点，含中途 aborted 中断）
##     - P2-2 逐段实时快照（LIGHT_EXTRA 开关下中间段均有当段实时 views 且与原序列逐段一致）与非必中物理反击日志（反击命中不标 compact_hit）
##     - P3-1 0.1% 小系数吸血守卫（不误合批、回复一致）
##     - P3-2 四开关独立性（关 COMPACT_SEQ 仍合批／免快照／限弹；关 LIGHT_EXTRA 恢复 effectJournal 快照；合批专属 batched_damaged 不污染 combo_hp）
##     - P3-3 started_popups 与 user_popups 计入 96 弹字上限
##     - P3-4 NaN 单段异常回退时精确还原随机流位置与剩余弹字额度

## 11. R2 核查反例回归：
##     - P2-1 公共事件改动目标（336 原地变身成物抗不同敌人）及无可见记录静默公共事件：检查点后作废外层行动伤害查表，
##       比对变身后首个重用档位伤害、B 最终 HP 与伤害账与逐段路径完全一致
##     - P2-2 同一紧凑分片内多次反击：通过 XSequencePlayer 逐帧验证两位反击者各有可见横幅播报且第二次反击在前一次反击动画等待结束后才开始
## 12. R3 核查反例回归：
##     - P2 非李逍遥全体技能（1 号角色 160 万剑诀、Troop 2 两敌满反击、4 倍速）两次反击动画同一帧开始，天启篇与关 COMPACT_SEQ 不拆段
##     - P3-1 after_hit 反击拆段前后 pushBaseLine 与 popBaseLine 数量相等且无基线栈下溢

class _QuietBattle extends XBattleScene:
	func _main() -> void:
		pass

class _BaseLineCountingPlayer extends XSequencePlayer:
	var push_count := 0
	var pop_count := 0
	var underflow := 0

	func _log_update() -> void:
		var before_len := methods.size()
		var head := str(methods[0][0]) if before_len > 0 else ""
		var before_base := base_lines.size()
		super._log_update()
		if methods.size() < before_len:
			if head == "pushBaseLine":
				push_count += 1
			elif head == "popBaseLine":
				pop_count += 1
				if before_base <= 0:
					underflow += 1

class _CEProbeLogic extends XBattleLogic:
	var invoke_calls := 0
	var checkpoints := 0
	var ce_id := 1
	var abort_at := 0

	func _invoke(u: XBattler, skill: Dictionary, target: XBattler) -> Array:
		var out := super._invoke(u, skill, target)
		invoke_calls += 1
		XStateEffects._reserves.append(ce_id)
		return out

	func run_seq_ce_checkpoint() -> Array:
		if aborted or _runner != null or is_event_waiting():
			return []
		if XBattleCommonEvent.direct_reserved(self) <= 0:
			return []
		checkpoints += 1
		XBattleCommonEvent.take(self)
		if abort_at > 0 and checkpoints >= abort_at:
			aborted = true
		return []


## R2 P2-1 专用探针：在指定目标（首敌 A）的 target 首次 _invoke 时预约指定公共事件（支持真实 336 变身与无日志静默事件）
class _CETransformLogic extends XBattleLogic:
	var trigger_target: XBattler = null
	var trigger_on_hit := 5  # whole 4 次 + target 第 1 次 = 第 5 次打在 A 上
	var target_hits := 0
	var reserve_ce_id := 0
	var poison_cache_target: XBattler = null
	var cache_size_before_cp := -1
	var cache_size_after_cp := -1
	var cp_ev_count := -1

	func _invoke(u: XBattler, skill: Dictionary, target: XBattler) -> Array:
		var out := super._invoke(u, skill, target)
		if is_same(target, trigger_target):
			target_hits += 1
			if target_hits == trigger_on_hit and reserve_ce_id > 0:
				XStateEffects._reserves.append(reserve_ce_id)
				if poison_cache_target != null and has_meta("_xiaoyao_act"):
					var meta: Dictionary = get_meta("_xiaoyao_act")
					var tid := poison_cache_target.get_instance_id()
					if meta.has("dmg_cache") and (meta.dmg_cache as Dictionary).has(tid):
						var entry: Dictionary = (meta.dmg_cache as Dictionary)[tid]
						var vals: Dictionary = entry.vals
						for k in 20:
							vals[k] = 999999999.0
		return out

	func run_seq_ce_checkpoint() -> Array:
		if has_meta("_xiaoyao_act"):
			var meta: Dictionary = get_meta("_xiaoyao_act")
			if meta.has("dmg_cache"):
				cache_size_before_cp = (meta.dmg_cache as Dictionary).size()
		var ev := super.run_seq_ce_checkpoint()
		cp_ev_count = ev.size()
		return ev

const ACTOR_ID := 165
const WEAPON_LUXIAN := 78
const WEAPON_XUANYUAN := 92
const TROOP_3 := 2    # 3 敌常规敌群（边界／守卫对照快跑）
const TROOP_8 := 357  # 8 敌大敌群（满编全员对照）
const SEED := "0000000000000766"

var results := []


func _ready() -> void:
	_run.call_deferred()


func check(label: String, ok: bool, detail = null) -> void:
	results.append({"name": label, "passed": ok})
	if not ok:
		print("FAIL ", label, " ", JSON.stringify(detail))


func _reset_switches() -> void:
	XXiaoyao.BATCH_HITS = true
	XXiaoyao.LIGHT_EXTRA = true
	XXiaoyao.POPUP_CAP = true
	XXiaoyao.COMPACT_SEQ = true
	XActor.REPLACE_ATTACK_TIANQI_VIEW = true


func _set_all_xiaoyao(on: bool) -> void:
	XXiaoyao.BATCH_HITS = on
	XXiaoyao.LIGHT_EXTRA = on
	XXiaoyao.POPUP_CAP = on
	XXiaoyao.COMPACT_SEQ = on


func _reset_tianqi() -> void:
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()


func _fixed_weapon(base_id: int) -> Dictionary:
	var w := XDB.rec("Weapons", base_id).duplicate(true)
	w["kind"] = "weapon"
	w["base"] = base_id
	return w


func _make_battle(tq: bool, troop: int, weapon_id: int, target_times: int, enemy_hp: float, extra_actors: Array = []) -> Array:
	var s: XState
	if tq:
		s = XTianqi.start_new_game(3, "jiusi", [ACTOR_ID])
		s.orb_seed = 1222  # T839 浸染默认开：入队按存档种子掷本命词条，先固定再入队
		XTianqi.take_pending()
		XTianqi._joining = true
		s.add_actor(ACTOR_ID)
		for aid in extra_actors:
			s.add_actor(int(aid))
		XTianqi._joining = false
		s.map_id = 4
		if not s.battle_slots.has(ACTOR_ID) and s.battle_slots.size() > 0:
			s.battle_slots[0] = ACTOR_ID
	else:
		_reset_tianqi()
		s = XState.new_game(int(XDB.plugin("Vitsuno_Difficulty").get("Init Difficulty ID", 2)), 1, [8])
		s.switches[2494] = true
		s.party.clear()
		s.battle_slots.clear()
		s.add_actor(ACTOR_ID)
		for aid in extra_actors:
			s.add_actor(int(aid))
	XState.current = s
	s.actor_max_level = 99
	var a := s.actor(ACTOR_ID)
	a.change_level_mv(99)
	if weapon_id > 0:
		var w := _fixed_weapon(weapon_id)
		a.equips[0] = w
		a.keep_unequippable = true
	a.add_param(0, 1e12)
	a.param_mark_dirty()
	a.param_refresh()
	a.recover_all()
	for aid in extra_actors:
		var m := s.actor(int(aid))
		m.change_level_mv(99)
		m.add_param(0, 1e12)
		m.param_mark_dirty()
		m.param_refresh()
		m.recover_all()
	var logic := XBattleLogic.new()
	logic.setup(troop, s, XBattleRandom.create(SEED))
	for e in logic.enemies:
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] = enemy_hp
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()
	logic.troop_events()
	if weapon_id > 0 and target_times > 1:
		var cur := 1 + floori(a.attack_times_add())
		var need := target_times - cur
		if need > 0 and a.equips[0] is Dictionary:
			var traits: Array = (a.equips[0].get("traits", []) as Array).duplicate(true)
			traits.append({"code": 34, "dataId": 0, "value": float(need)})
			a.equips[0]["traits"] = traits
			a.param_mark_dirty()
			a.param_refresh()
	return [logic, a, s]


## 统计行动日志中每个敌人的 record_hp、combo_hits、combo_hp、HP 弹字数
func _summarize(logic: XBattleLogic, logs: Array) -> Dictionary:
	var rec_by_idx := {}
	var combo_hits := 0
	var combo_hp := 0.0
	var popups_by_idx := {}
	for i in logic.enemies.size():
		rec_by_idx[i] = 0.0
		popups_by_idx[i] = 0
	for l in logs:
		if not (l is Dictionary) or str(l.get("type", "")) != "hit":
			continue
		var idx := logic.enemies.find(l.target)
		if idx < 0:
			continue
		rec_by_idx[idx] = float(rec_by_idx[idx]) + float(l.get("record_hp", 0.0))
		if not bool(l.get("missed", false)) and not bool(l.get("evaded", false)):
			combo_hits += int(l.get("combo_hits", 1))
			combo_hp += float(XComboCounter.hit_value(l))
			var pcnt := (l.get("extra", []) as Array).size() + (l.get("extra_popups", []) as Array).size()
			var shown: Dictionary = l.get("shown", {"hp": l.get("hp", 0.0)})
			var pq: Array = l.get("popupQueue", [])
			var has_main: bool = not bool(l.get("element_immune", false)) and (
				float(shown.get("hp", 0.0)) != 0.0
				or l.has("popup_hp")
				or pq.any(func(row): return bool(row.get("hpAffected", false)))
			)
			if has_main and not bool(l.get("suppress_main_popup", false)):
				pcnt += 1
			popups_by_idx[idx] = int(popups_by_idx[idx]) + pcnt
	var enemies_sig := []
	for e in logic.enemies:
		enemies_sig.append([e.hp, e.mp, e.tp, e.is_dead(), e.state_ids.duplicate(), e.shield])
	var rng_next := logic._rule().next_float("verify_after")
	return {
		"enemies": enemies_sig,
		"rec": rec_by_idx,
		"combo_hits": combo_hits,
		"combo_hp": combo_hp,
		"popups": popups_by_idx,
		"rng_next": rng_next,
		"batched_hits": XXiaoyao.last_batched_hits,
		"batch_calls": XXiaoyao.last_batch_calls,
	}


func _compare_pair(label: String, tq: bool, troop: int, sid: int, weapon_id: int, target_times: int, enemy_hp: float,
		rig_fn := Callable(), expect_batched := true, check_rng := true) -> Dictionary:
	_set_all_xiaoyao(false)
	var b0 := _make_battle(tq, troop, weapon_id, target_times, enemy_hp)
	var l0: XBattleLogic = b0[0]
	var a0: XActor = b0[1]
	var sk0 := XDB.rec("Skills", sid).duplicate(true)
	if rig_fn.is_valid():
		rig_fn.call(l0, a0, sk0)
	var logs0 := l0.act(a0, sk0, l0.enemies[0])
	var s0 := _summarize(l0, logs0)

	_set_all_xiaoyao(true)
	var b1 := _make_battle(tq, troop, weapon_id, target_times, enemy_hp)
	var l1: XBattleLogic = b1[0]
	var a1: XActor = b1[1]
	var sk1 := XDB.rec("Skills", sid).duplicate(true)
	if rig_fn.is_valid():
		rig_fn.call(l1, a1, sk1)
	var logs1 := l1.act(a1, sk1, l1.enemies[0])
	var s1 := _summarize(l1, logs1)

	check(label + ".enemies_exact", s0.enemies == s1.enemies, {"off": s0.enemies, "on": s1.enemies})
	check(label + ".record_hp_exact", s0.rec == s1.rec, {"off": s0.rec, "on": s1.rec})
	check(label + ".combo_hits_exact", s0.combo_hits == s1.combo_hits, {"off": s0.combo_hits, "on": s1.combo_hits})
	check(label + ".combo_hp_close", is_equal_approx(float(s0.combo_hp), float(s1.combo_hp)), {"off": s0.combo_hp, "on": s1.combo_hp})
	if check_rng:
		check(label + ".rng_aligned", s0.rng_next == s1.rng_next, {"off": s0.rng_next, "on": s1.rng_next})
	if expect_batched:
		check(label + ".did_batch", int(s1.batch_calls) > 0 and int(s1.batched_hits) > 0, {"calls": s1.batch_calls, "hits": s1.batched_hits})
	else:
		check(label + ".did_not_batch", int(s1.batch_calls) == 0, {"calls": s1.batch_calls, "hits": s1.batched_hits})
	_reset_tianqi()
	return {"off": s0, "on": s1}


func _run() -> void:
	XSave.dir_override = "user://test_xiyou_xiaoyao_batch"
	XConfig.path_override = XSave.dir().path_join("options.json")
	_reset_switches()

	# 1. 西游档常规血量：8 敌满编（无专武 times=1、戮仙剑 times=4/12）、3 敌（轩辕剑 times=4、叠连击 times=8/20）
	_compare_pair("xiyou_no_weapon_t1", false, TROOP_8, 9926, 0, 1, 1e15, Callable(), true)
	var r4 := _compare_pair("xiyou_luxian_t4", false, TROOP_8, 9926, WEAPON_LUXIAN, 4, 1e15, Callable(), true)
	check("xiyou_luxian_t4.popups_44", int(r4.on.popups[0]) == 44, r4.on.popups)
	_compare_pair("xiyou_xuanyuan_t4", false, TROOP_3, 9926, WEAPON_XUANYUAN, 4, 1e15, Callable(), true)
	_compare_pair("xiyou_luxian_t8", false, TROOP_3, 9926, WEAPON_LUXIAN, 8, 1e15, Callable(), true)
	var r12 := _compare_pair("xiyou_luxian_t12", false, TROOP_8, 9926, WEAPON_LUXIAN, 12, 1e15, Callable(), true)
	check("xiyou_luxian_t12.popups_capped_96", int(r12.on.popups[0]) == 96 and int(r12.off.popups[0]) == 132, {"on": r12.on.popups[0], "off": r12.off.popups[0]})
	var r20 := _compare_pair("xiyou_luxian_t20", false, TROOP_3, 9926, WEAPON_LUXIAN, 20, 1e15, Callable(), true)
	check("xiyou_luxian_t20.popups_capped_96", int(r20.on.popups[0]) == 96 and int(r20.off.popups[0]) == 220, {"on": r20.on.popups[0], "off": r20.off.popups[0]})

	# 2. 超 2^53 大血量（1e16 与 1e20 木桩）
	_compare_pair("xiyou_huge_1e16", false, TROOP_3, 9926, WEAPON_LUXIAN, 8, 1e16, Callable(), true)
	_compare_pair("xiyou_huge_1e20", false, TROOP_3, 9926, WEAPON_LUXIAN, 8, 1e20, Callable(), true)

	# 3. 击杀判定：首段击杀、半路击杀、无 IMMORTAL 中途致死
	_compare_pair("xiyou_kill_instant", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 100.0, Callable(), true)
	_compare_pair("xiyou_kill_midway", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 5e11, Callable(), true)
	# 去掉 setup 里的 IMMORTAL 验证中途致死退回逐段且逐位一致
	var strip_immortal := func(_lg, _a, sk: Dictionary):
		var setup_list: Array = sk.yepSeq.setup
		sk.yepSeq.setup = setup_list.filter(func(c): return str(c[0]).to_upper() != "IMMORTAL")
	_compare_pair("xiyou_kill_no_immortal", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 5e11, strip_immortal, true)

	# 4. 守卫退回逐段（原生护盾、护盾账本、异化敌人、轮回困难 1460 附伤、受伤解除状态、自动复活 2560）
	_compare_pair("guard_native_shield", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 1e15, func(lg, _a, _sk):
		for e in lg.enemies:
			e.shield = 5e11
	, false)
	_compare_pair("guard_shield_ledger", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 1e15, func(lg, _a, _sk):
		for e in lg.enemies:
			XShieldLedger.grant(e, "test_t766", 5e11, 3)
	, false)
	_compare_pair("guard_alien_enemy", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 1e15, func(lg, _a, _sk):
		for e in lg.enemies:
			e.alien = {"variant": "mirror", "boss": false, "shieldGranted": true, "mirrorRound": 0, "mirrorCharged": true, "plagueRound": 0, "drainRound": 0}
	, false)
	var r1460 := _compare_pair("guard_lunhui_1460", false, TROOP_3, 9926, WEAPON_LUXIAN, 8, 1e15, func(_lg, a, _sk):
		a.add_state(1460)
	, false)
	check("guard_lunhui_1460.popups_capped_96", int(r1460.on.popups[0]) <= 96 and int(r1460.off.popups[0]) > 96, {"on": r1460.on.popups[0], "off": r1460.off.popups[0]})
	# 受伤解除状态（State 7 愤怒 50% 受伤解除）：带状态时守卫为 false 退回逐段，解除后允许后续段合批，总结果与逐段完全一致
	var brbd := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var lrbd: XBattleLogic = brbd[0]
	lrbd.enemies[0].add_state(7)
	check("guard_remove_by_damage.blocked_while_affected", not XXiaoyao._can_batch(lrbd, brbd[1], XDB.rec("Skills", 9926), lrbd.enemies[0]))
	_compare_pair("guard_remove_by_damage", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 1e15, func(lg, _a, _sk):
		for e in lg.enemies:
			e.add_state(7)
	, true)
	_compare_pair("guard_revive_2560", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 100.0, func(lg, _a, _sk):
		lg.state.set_variable(1597, 2)
		for e in lg.enemies:
			e.add_state(2560)
	, false)

	# 5. 奈叶队友共享击杀
	_set_all_xiaoyao(false)
	var bn0 := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 100.0, [XNanoha.ACTOR])
	var ln0: XBattleLogic = bn0[0]
	ln0.act(bn0[1], XDB.rec("Skills", 9926), ln0.enemies[0])
	var n0_adapt := float((bn0[2] as XState).flags.get(XNanoha.ADAPT_FLAG, {}).get(str(XNanoha.ACTOR), 0.0))

	_set_all_xiaoyao(true)
	var bn1 := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 100.0, [XNanoha.ACTOR])
	var ln1: XBattleLogic = bn1[0]
	ln1.act(bn1[1], XDB.rec("Skills", 9926), ln1.enemies[0])
	var n1_adapt := float((bn1[2] as XState).flags.get(XNanoha.ADAPT_FLAG, {}).get(str(XNanoha.ACTOR), 0.0))
	check("nanoha_shared_kill_exact", n0_adapt > 0.0 and n0_adapt == n1_adapt, {"off": n0_adapt, "on": n1_adapt})

	# 6. 多回合轨迹（连续 3 次施放）
	_set_all_xiaoyao(false)
	var bm0 := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var lm0: XBattleLogic = bm0[0]
	var am0: XActor = bm0[1]
	var skm := XDB.rec("Skills", 9926)
	var mt0 := []
	for _t in 3:
		lm0.act(am0, skm, lm0.enemies[0])
		mt0.append(lm0.enemies.map(func(e): return [e.hp, e.tp, e.is_dead()]))

	_set_all_xiaoyao(true)
	var bm1 := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var lm1: XBattleLogic = bm1[0]
	var am1: XActor = bm1[1]
	var mt1 := []
	for _t in 3:
		lm1.act(am1, skm, lm1.enemies[0])
		mt1.append(lm1.enemies.map(func(e): return [e.hp, e.tp, e.is_dead()]))
	check("multi_turn_3_exact", mt0 == mt1, {"off": mt0, "on": mt1})

	# 7. 四开关独立回退验证
	_reset_switches()
	XXiaoyao.POPUP_CAP = false
	var bp := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 12, 1e15)
	var sp := _summarize(bp[0], (bp[0] as XBattleLogic).act(bp[1], XDB.rec("Skills", 9926), (bp[0] as XBattleLogic).enemies[0]))
	check("switch_popup_cap_off_132", int(sp.popups[0]) == 132, sp.popups[0])

	_set_all_xiaoyao(false)
	var bref3 := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var sref3 := _summarize(bref3[0], (bref3[0] as XBattleLogic).act(bref3[1], XDB.rec("Skills", 9926), (bref3[0] as XBattleLogic).enemies[0]))

	_reset_switches()
	XXiaoyao.BATCH_HITS = false
	var bb := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var sb := _summarize(bb[0], (bb[0] as XBattleLogic).act(bb[1], XDB.rec("Skills", 9926), (bb[0] as XBattleLogic).enemies[0]))
	check("switch_batch_hits_off", int(sb.batch_calls) == 0 and sb.enemies == sref3.enemies and sb.rec == sref3.rec, sb.batch_calls)

	_reset_switches()
	XXiaoyao.LIGHT_EXTRA = false
	var bl := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var logs_l := (bl[0] as XBattleLogic).act(bl[1], XDB.rec("Skills", 9926), (bl[0] as XBattleLogic).enemies[0])
	var sl := _summarize(bl[0], logs_l)
	var l_batched_hits := logs_l.filter(func(x): return x is Dictionary and x.get("type") == "hit" and int(x.get("combo_hits", 1)) > 1)
	var l_has_journal := not l_batched_hits.is_empty() and l_batched_hits.all(func(x): return not (x.get("effectJournal", []) as Array).is_empty())
	var l_has_batched_flag := not l_batched_hits.is_empty() and l_batched_hits.all(func(x): return bool(x.get("batched_damaged", false)))
	check("switch_light_extra_off", sl.enemies == sref3.enemies and sl.rec == sref3.rec and l_has_journal and l_has_batched_flag, {"batched": l_batched_hits.size(), "has_journal": l_has_journal, "batched_damaged": l_has_batched_flag})

	_reset_switches()
	XXiaoyao.COMPACT_SEQ = false
	var bc := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var logs_c := (bc[0] as XBattleLogic).act(bc[1], XDB.rec("Skills", 9926), (bc[0] as XBattleLogic).enemies[0])
	var sc := _summarize(bc[0], logs_c)
	var waits_c := logs_c.filter(func(x): return x is Dictionary and x.get("type") == "seq" and x.get("name") == "WAIT").size()
	var c_compact_marked := logs_c.filter(func(x): return x is Dictionary and bool(x.get("compact_hit", false))).size()
	var c_journals_empty := logs_c.filter(func(x): return x is Dictionary and x.get("type") == "hit").all(func(x): return (x.get("effectJournal", []) as Array).is_empty())
	check("switch_compact_seq_off", waits_c == 120 and c_compact_marked == 0 and sc.enemies == sref3.enemies, {"waits": waits_c, "compact": c_compact_marked})
	# P3-2：关 COMPACT_SEQ 时，BATCH_HITS（whole 阶段合批）、LIGHT_EXTRA（清空 effectJournal）与 POPUP_CAP 仍各自独立生效
	check("switch_compact_seq_off_keeps_batch_and_light", int(sc.batch_calls) > 0 and c_journals_empty, {"batch_calls": sc.batch_calls, "light": c_journals_empty})
	var bc12 := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 12, 1e15)
	var sc12 := _summarize(bc12[0], (bc12[0] as XBattleLogic).act(bc12[1], XDB.rec("Skills", 9926), (bc12[0] as XBattleLogic).enemies[0]))
	check("switch_compact_seq_off_keeps_popup_cap_96", int(sc12.popups[0]) == 96, sc12.popups[0])

	# 8. 天启篇：专武普攻替换 10753（78/92）、白晶晶穿肠 10720、开关回退、以及 10753/9926 COMPACT_SEQ 对照
	_reset_switches()
	var bt78 := _make_battle(true, TROOP_3, WEAPON_LUXIAN, 2, 1e12)
	var at78: XActor = bt78[1]
	check("tianqi_luxian_attack_10753", at78.attack_skill_id() == 10753, at78.attack_skill_id())
	XActor.REPLACE_ATTACK_TIANQI_VIEW = false
	check("tianqi_luxian_switch_off_9926", at78.attack_skill_id() == 9926, at78.attack_skill_id())
	XActor.REPLACE_ATTACK_TIANQI_VIEW = true

	var bt92 := _make_battle(true, TROOP_3, WEAPON_XUANYUAN, 2, 1e12)
	check("tianqi_xuanyuan_attack_10753", (bt92[1] as XActor).attack_skill_id() == 10753, (bt92[1] as XActor).attack_skill_id())

	# 白晶晶穿肠 1620
	var sbj := XTianqi.start_new_game(3, "jiusi", [76])
	sbj.orb_seed = 1222  # T839 浸染默认开：入队按存档种子掷本命词条，先固定再入队
	XTianqi.take_pending()
	XTianqi._joining = true
	sbj.add_actor(76)
	XTianqi._joining = false
	XState.current = sbj
	sbj.actor_max_level = 99
	var bj := sbj.actor(76)
	bj.change_level_mv(99)
	bj.equips[0] = _fixed_weapon(1620)
	bj.keep_unequippable = true
	check("tianqi_baijingjing_1620_attack_10720", bj.attack_skill_id() == 10720, bj.attack_skill_id())
	_reset_tianqi()

	# 天启篇 10753（times=2、times=4）与 9926（times=1）COMPACT_SEQ 开 vs 关逐位一致
	_compare_pair("tianqi_10753_t2", true, TROOP_3, 10753, WEAPON_LUXIAN, 2, 1e12, Callable(), false)
	_compare_pair("tianqi_10753_t4", true, TROOP_3, 10753, WEAPON_LUXIAN, 4, 1e12, Callable(), false)
	_compare_pair("tianqi_9926_t1", true, TROOP_3, 9926, WEAPON_LUXIAN, 1, 1e12, Callable(), false)

	# 9. XBattleStream 逐段流一致性（西游档 9926 times=4 + 天启篇 10753 times=2）
	_reset_switches()
	for pair in [["stream_xiyou_9926_t4", false, 9926, 4], ["stream_tianqi_10753_t2", true, 10753, 2]]:
		var b_sync := _make_battle(pair[1], TROOP_8, WEAPON_LUXIAN, pair[3], 1e15)
		var l_sync: XBattleLogic = b_sync[0]
		var logs_sync := l_sync.act(b_sync[1], XDB.rec("Skills", pair[2]), l_sync.enemies[0])
		var sum_sync := _summarize(l_sync, logs_sync)

		var b_st := _make_battle(pair[1], TROOP_8, WEAPON_LUXIAN, pair[3], 1e15)
		var l_st: XBattleLogic = b_st[0]
		var st := XBattleStream.start(l_st, b_st[1], XDB.rec("Skills", pair[2]), l_st.enemies[0])
		st.finish()
		var sum_st := _summarize(l_st, st.out)
		check(pair[0] + ".mismatches_0", st.mismatches == 0, st.mismatches)
		check(pair[0] + ".enemies_exact", sum_sync.enemies == sum_st.enemies, [sum_sync.enemies, sum_st.enemies])
		check(pair[0] + ".rec_exact", sum_sync.rec == sum_st.rec, [sum_sync.rec, sum_st.rec])
		check(pair[0] + ".rng_exact", sum_sync.rng_next == sum_st.rng_next, [sum_sync.rng_next, sum_st.rng_next])
		_reset_tianqi()

	# 10. R1 核查反例与回归断言（P1 / P2-1 / P2-2 / P3-1 / P3-2 / P3-3 / P3-4）
	_test_p1_hubris_boss_segments()
	_test_p2_1_common_event_checkpoints()
	_test_p2_2_views_and_counter_logs()
	_test_p3_1_small_lifesteal_guard()
	_test_p3_3_started_and_user_popups_cap()
	_test_p3_4_nan_rollback()

	# 11. R2 核查反例与回归断言（P2-1 公共事件变身/静默事件作废查表；P2-2 同分片多次反击逐帧不覆盖）
	_test_r2_ce_transform_invalidates_cache()
	await _test_r2_multi_counter_visual()

	# 12. R3 核查反例与回归断言（P2 非李逍遥全体技能两次反击同帧开始、天启篇与关开关不拆段）
	await _test_r3_non_xiaoyao_counter_same_frame()

	_reset_switches()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size(), "results": results}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## P1：狂妄首领分段、扬名倍率、后续段物攻、总伤害与击杀账（含自己穿狂妄与队友贡献两种路径）
func _test_p1_hubris_boss_segments() -> void:
	var mark_boss := func(lg: XBattleLogic) -> void:
		for e in lg.enemies:
			var rec: Dictionary = e.data().duplicate(true)
			rec["name"] = "【首领】" + str(rec.get("name", ""))
			e.horseman = {"rec": rec, "knight": false}
			e.param_mark_dirty()
			e.param_refresh()
			e.recover_all()

	# (a) 李逍遥自穿戮仙剑 + 狂妄（合法槽位），3 首领 HP=1e10，times=4：全关 vs 仅关 BATCH vs 全开三态完全一致
	var runs := {}
	for tag in ["all_off", "batch_off", "all_on"]:
		if tag == "all_off":
			_set_all_xiaoyao(false)
		elif tag == "batch_off":
			_reset_switches()
			XXiaoyao.BATCH_HITS = false
		else:
			_reset_switches()
		var b := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e10)
		var lg: XBattleLogic = b[0]
		var a: XActor = b[1]
		mark_boss.call(lg)
		var hub := XGear.template("armor", XHubris.ARMOR).duplicate(true)
		var slot := a.equip_slots().find(int(hub.get("etypeId", 0)))
		a.equips[slot] = hub
		a.param_mark_dirty()
		a.param_refresh()
		var logs := lg.act(a, XDB.rec("Skills", 9926), lg.enemies[0])
		var sum := _summarize(lg, logs)
		var segs := lg.enemies.map(func(e): return int(XHubris._seg.get(e, 0)))
		var killed := lg.enemies.map(func(e): return bool(XHubris._killed.get(e, false)))
		var total_dmg := float(sum.rec[0]) + float(sum.rec[1]) + float(sum.rec[2])
		runs[tag] = {
			"pending": XHubris.pending(hub),
			"bonus": XHubris.active_bonus(a),
			"atk": a.atk,
			"segs": segs,
			"killed": killed,
			"total_dmg": total_dmg,
			"rec": sum.rec,
			"enemies": sum.enemies,
			"combo_hits": sum.combo_hits,
			"rng_next": sum.rng_next,
			"batch_calls": sum.batch_calls,
		}
	var base: Dictionary = runs["all_off"]
	for tag in ["batch_off", "all_on"]:
		var cur: Dictionary = runs[tag]
		check("p1_hubris_boss." + tag + ".pending_exact", cur.pending == base.pending and int(cur.pending) == 42, {"off": base.pending, tag: cur.pending})
		check("p1_hubris_boss." + tag + ".segs_exact", cur.segs == base.segs and cur.segs == [9, 9, 9], {"off": base.segs, tag: cur.segs})
		check("p1_hubris_boss." + tag + ".bonus_and_atk_exact", cur.bonus == base.bonus and cur.atk == base.atk and float(cur.bonus) > 1.0, {"off": [base.bonus, base.atk], tag: [cur.bonus, cur.atk]})
		check("p1_hubris_boss." + tag + ".total_dmg_exact", cur.total_dmg == base.total_dmg and cur.rec == base.rec, {"off": base.total_dmg, tag: cur.total_dmg})
		check("p1_hubris_boss." + tag + ".killed_and_enemies_exact", cur.killed == base.killed and cur.enemies == base.enemies, {"off": base.killed, tag: cur.killed})
		check("p1_hubris_boss." + tag + ".rng_and_no_batch", cur.rng_next == base.rng_next and int(cur.batch_calls) == 0, {"rng": [base.rng_next, cur.rng_next], "calls": cur.batch_calls})

	# (b) 队友穿狂妄先打过首领，李逍遥不穿狂妄再收割：队友盛名与首领分段照样一致
	var ally_runs := {}
	for on in [false, true]:
		_set_all_xiaoyao(on)
		var b := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e10, [1])
		var lg: XBattleLogic = b[0]
		var a: XActor = b[1]
		var st: XState = b[2]
		mark_boss.call(lg)
		var ally := st.actor(1)
		var hub := XGear.template("armor", XHubris.ARMOR).duplicate(true)
		ally.keep_unequippable = true
		ally.equips[ally.equip_slots().find(int(hub.get("etypeId", 0)))] = hub
		ally.param_mark_dirty()
		ally.param_refresh()
		for e in lg.enemies:
			lg.act(ally, XDB.rec("Skills", 1), e)
		var logs := lg.act(a, XDB.rec("Skills", 9926), lg.enemies[0])
		var sum := _summarize(lg, logs)
		ally_runs[on] = {
			"pending": XHubris.pending(hub),
			"bonus": XHubris.active_bonus(ally),
			"segs": lg.enemies.map(func(e): return int(XHubris._seg.get(e, 0))),
			"rec": sum.rec,
			"batch_calls": sum.batch_calls,
		}
	check("p1_hubris_ally_contrib.exact", ally_runs[false].pending == ally_runs[true].pending and int(ally_runs[true].pending) == 28 and ally_runs[false].bonus == ally_runs[true].bonus and ally_runs[false].segs == ally_runs[true].segs and ally_runs[false].rec == ally_runs[true].rec and int(ally_runs[true].batch_calls) == 0, ally_runs)
	_reset_switches()


## P2-1：公共事件检查点（每次 _invoke 注入预约，原序列 vs 紧凑序列检查点均 31 次；中途 aborted 中断段数也一致）
func _test_p2_1_common_event_checkpoints() -> void:
	for abort_at in [0, 5]:
		var res := {}
		for compact in [false, true]:
			_reset_switches()
			XXiaoyao.BATCH_HITS = false
			XXiaoyao.COMPACT_SEQ = compact
			_reset_tianqi()
			var s := XState.new_game(int(XDB.plugin("Vitsuno_Difficulty").get("Init Difficulty ID", 2)), 1, [8])
			s.switches[2494] = true
			s.party.clear()
			s.battle_slots.clear()
			s.add_actor(ACTOR_ID)
			XState.current = s
			s.actor_max_level = 99
			var a := s.actor(ACTOR_ID)
			a.change_level_mv(99)
			a.add_param(0, 1e12)
			a.param_mark_dirty()
			a.param_refresh()
			a.recover_all()
			var lg := _CEProbeLogic.new()
			lg.abort_at = abort_at
			lg.setup(TROOP_3, s, XBattleRandom.create(SEED))
			for e in lg.enemies:
				var p: Array = (e.data().params as Array).map(func(v): return float(v))
				p[0] = 1e15
				e.zq_ref = {"p": p, "k": 1.0}
				e.param_mark_dirty()
				e.param_refresh()
				e.recover_all()
			lg.troop_events()
			XStateEffects._reserves.clear()
			var logs := lg.act(a, XDB.rec("Skills", 9926), lg.enemies[0])
			var sum := _summarize(lg, logs)
			XStateEffects._reserves.clear()
			res[compact] = {"invokes": lg.invoke_calls, "checkpoints": lg.checkpoints, "enemies": sum.enemies, "rec": sum.rec, "aborted": lg.aborted}
		if abort_at == 0:
			check("p2_1_ce_checkpoints_31_exact", res[false].invokes == 33 and res[true].invokes == 33 and res[false].checkpoints == 31 and res[true].checkpoints == 31 and res[false].enemies == res[true].enemies and res[false].rec == res[true].rec, res)
		else:
			check("p2_1_ce_mid_abort_exact", res[false].aborted and res[true].aborted and res[false].invokes == res[true].invokes and res[false].checkpoints == res[true].checkpoints and res[false].enemies == res[true].enemies, res)
	_reset_switches()


## P2-2：逐段实时快照（LIGHT_EXTRA 开关下中间段均有当段实时 views）与非必中物理反击日志（反击命中不标 compact_hit）
func _test_p2_2_views_and_counter_logs() -> void:
	# (a) 逐段实时 views 轨迹对照：全关 vs 仅关 BATCH（LIGHT_EXTRA=true）vs 关 BATCH+LIGHT（LIGHT_EXTRA=false）
	_set_all_xiaoyao(false)
	var b0 := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var lg0: XBattleLogic = b0[0]
	var logs0 := lg0.act(b0[1], XDB.rec("Skills", 9926), lg0.enemies[0])
	var e0_hp_trace := func(lg: XBattleLogic, logs: Array) -> Array:
		var out := []
		var target: XBattler = lg.enemies[0]
		for x in logs:
			if x is Dictionary and x.get("type") == "hit" and is_same(x.get("target"), target):
				var v: Dictionary = x.get("views", {})
				out.append(float(v[target].hp) if v.has(target) else -1.0)
		return out
	var ref_trace: Array = e0_hp_trace.call(lg0, logs0)

	for light_on in [true, false]:
		_reset_switches()
		XXiaoyao.BATCH_HITS = false
		XXiaoyao.LIGHT_EXTRA = light_on
		var b1 := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
		var lg1: XBattleLogic = b1[0]
		var logs1 := lg1.act(b1[1], XDB.rec("Skills", 9926), lg1.enemies[0])
		var trace1: Array = e0_hp_trace.call(lg1, logs1)
		var all_present := not trace1.has(-1.0)
		var strictly_changing := trace1.size() >= 2 and float(trace1[0]) > float(trace1[-1])
		var tag := "light_on" if light_on else "light_off"
		check("p2_2_views_realtime_" + tag, all_present and strictly_changing and trace1 == ref_trace, {"len": [ref_trace.size(), trace1.size()], "first_last": [trace1[0], trace1[-1]] if not trace1.is_empty() else []})

	# (b) 非必中物理变体＋高反击敌人（State 2567 cnt=0.5）：反击次数一致、结算一致、0 条反击命中标 compact_hit
	var counter_res := {}
	for on in [false, true]:
		_set_all_xiaoyao(on)
		var b := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
		var lg: XBattleLogic = b[0]
		var a: XActor = b[1]
		for e in lg.enemies:
			e.add_state(2567)  # 界王拳：cnt +0.5，无副作用脚本
		var sk := XDB.rec("Skills", 9926).duplicate(true)
		sk["hitType"] = 1  # 物理非必中，使敌人可触发反击
		var logs := lg.act(a, sk, lg.enemies[0])
		var sum := _summarize(lg, logs)
		var counters := 0
		var compact_counter_hits := 0
		var compact_after_counter := 0
		for i in logs.size():
			var x = logs[i]
			if not (x is Dictionary):
				continue
			if x.get("type") == "counter":
				counters += 1
			elif x.get("type") == "hit":
				var is_compact := bool(x.get("compact_hit", false))
				if is_compact and not is_same(x.get("user"), a):
					compact_counter_hits += 1
				var prev_c: bool = i >= 1 and logs[i - 1] is Dictionary and logs[i - 1].get("type") == "counter"
				var next_c: bool = i + 1 < logs.size() and logs[i + 1] is Dictionary and logs[i + 1].get("type") == "counter" and bool(logs[i + 1].get("after_hit", false))
				if is_compact and (prev_c or next_c):
					compact_after_counter += 1
		counter_res[on] = {"counters": counters, "compact_counter_hits": compact_counter_hits, "compact_after_counter": compact_after_counter, "actor_hp": a.hp, "enemies": sum.enemies, "rec": sum.rec, "rng": sum.rng_next}
	check("p2_2_counter_logs_preserved", counter_res[false].counters > 0 and counter_res[false].counters == counter_res[true].counters and counter_res[true].compact_counter_hits == 0 and counter_res[true].compact_after_counter == 0 and counter_res[false].actor_hp == counter_res[true].actor_hp and counter_res[false].enemies == counter_res[true].enemies and counter_res[false].rng == counter_res[true].rng, counter_res)
	_reset_switches()


## P3-1：0.1% 小系数吸血守卫（不靠固定 100 伤害样本，按标签与系数排除）
func _test_p3_1_small_lifesteal_guard() -> void:
	var ls_rig := func(_lg, a: XActor, sk: Dictionary):
		sk["lifeSteal"] = {"hpRate": 0.001, "hpFlat": 0, "allNull": false, "hpNull": false}
		a.hp = 1.0
	var b_chk := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var sk_chk := XDB.rec("Skills", 9926).duplicate(true)
	sk_chk["lifeSteal"] = {"hpRate": 0.001, "hpFlat": 0, "allNull": false, "hpNull": false}
	check("p3_1_small_lifesteal_guard_blocks", not XXiaoyao._can_batch(b_chk[0], b_chk[1], sk_chk, (b_chk[0] as XBattleLogic).enemies[0]))
	var hp_after := {}
	for on in [false, true]:
		_set_all_xiaoyao(on)
		var b := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
		var lg: XBattleLogic = b[0]
		var a: XActor = b[1]
		var sk := XDB.rec("Skills", 9926).duplicate(true)
		ls_rig.call(lg, a, sk)
		lg.act(a, sk, lg.enemies[0])
		hp_after[on] = [a.hp, XXiaoyao.last_batch_calls]
	check("p3_1_small_lifesteal_heals_exact", float(hp_after[false][0]) > 1.0 and hp_after[false][0] == hp_after[true][0] and int(hp_after[true][1]) == 0, hp_after)
	_reset_switches()


## P3-3：started_popups 与 user_popups 的 HP 数字也计入 96 弹字上限（非 HP 行保留）
func _test_p3_3_started_and_user_popups_cap() -> void:
	_reset_switches()
	var b := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var lg: XBattleLogic = b[0]
	var a: XActor = b[1]
	var e0: XEnemy = lg.enemies[0]
	var sk := XDB.rec("Skills", 9926)
	XXiaoyao.begin_action(lg, a, sk)
	var t_hp_popups := 0
	var u_hp_popups := 0
	var u_mp_kept := 0
	for _i in 60:
		var hit := {
			"type": "hit",
			"user": a,
			"target": e0,
			"skill": sk,
			"missed": false,
			"evaded": false,
			"hp": 100.0,
			"shown": {"hp": 100.0, "mp": 0.0, "tp": 0.0},
			"popupQueue": [{"hpAffected": true, "hpDamage": 100.0}],
			"started_popups": [
				{"hpAffected": true, "hpDamage": 50.0, "mpDamage": 0.0, "tpDamage": 0.0},
				{"hpAffected": true, "hpDamage": 25.0, "mpDamage": 0.0, "tpDamage": 0.0},
			],
			"started_split": 1,
			"user_popups": [
				{"hpAffected": true, "hpDamage": -10.0, "mpDamage": 5.0, "tpDamage": 0.0},
				{"hpAffected": true, "hpDamage": -10.0, "mpDamage": 0.0, "tpDamage": 0.0},
			],
		}
		XXiaoyao.cap_hits(lg, [hit])
		for row in hit.started_popups:
			if bool(row.hpAffected):
				t_hp_popups += 1
		if not bool(hit.get("suppress_main_popup", false)):
			t_hp_popups += 1
		for row in hit.user_popups:
			if bool(row.hpAffected):
				u_hp_popups += 1
			if float(row.mpDamage) != 0.0:
				u_mp_kept += 1
	XXiaoyao.end_action(lg)
	check("p3_3_started_and_user_popups_capped_96", t_hp_popups == 96 and u_hp_popups == 96 and u_mp_kept == 60, {"target_hp": t_hp_popups, "user_hp": u_hp_popups, "user_mp": u_mp_kept})


## P3-4：单段计算异常（NaN）中断合批时，精确回滚该段随机数位置与未用弹字额度
func _test_p3_4_nan_rollback() -> void:
	_reset_switches()
	# 先用同种子预览前 6 段的 (roll, crit)，挑出一个不等于预校验 probe_key 且首次出现的段作为中途 NaN 目标，
	# 以及第 0 段本身（确保第 0 段与中途段两条路径都真进了循环后回滚）
	var b_scan := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var lg_scan: XBattleLogic = b_scan[0]
	var a_scan: XActor = b_scan[1]
	var e_scan: XEnemy = lg_scan.enemies[0]
	var sk := XDB.rec("Skills", 9926)
	var cri_rate := lg_scan.item_cri(a_scan, sk, e_scan)
	var probe_key := 2 + (1 if (cri_rate >= 1.0 or XStateEffects.force_critical) else 0)
	var seq_keys: Array[int] = []
	for _i in 6:
		lg_scan._float("reflection")
		lg_scan._float("counter")
		lg_scan._float("hit")
		lg_scan._float("evade")
		var crit: bool = lg_scan._float("critical") < cri_rate or XStateEffects.force_critical
		var roll := int(floorf(lg_scan._rule().next_float("formula", str(XXiaoyao.SKILL_WANJIAN)) * 10.0))
		lg_scan._rule().next_int_inclusive(0, 0, "variance_a")
		lg_scan._rule().next_int_inclusive(0, 0, "variance_b")
		seq_keys.append(roll * 2 + (1 if crit else 0))
	var mid_idx := -1
	for i in range(1, seq_keys.size()):
		if seq_keys[i] != probe_key and not seq_keys.slice(0, i).has(seq_keys[i]):
			mid_idx = i
			break
	check("p3_4_nan_found_mid_idx", mid_idx > 0, {"keys": seq_keys, "probe": probe_key})
	if mid_idx <= 0:
		return

	for fail_idx in [mid_idx, 0]:
		var fail_key := seq_keys[fail_idx]
		# 对照流：精确只消费前 fail_idx 段（每段 8 次）后的下一个随机数
		var b_exp := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
		var lg_exp: XBattleLogic = b_exp[0]
		for _i in fail_idx:
			lg_exp._float("reflection")
			lg_exp._float("counter")
			lg_exp._float("hit")
			lg_exp._float("evade")
			lg_exp._float("critical")
			lg_exp._rule().next_float("formula", str(XXiaoyao.SKILL_WANJIAN))
			lg_exp._rule().next_int_inclusive(0, 0, "variance_a")
			lg_exp._rule().next_int_inclusive(0, 0, "variance_b")
		var exp_draws := lg_exp._rule().draws
		var exp_next := lg_exp._rule().next_float("verify_nan_rollback")

		var b_act := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
		var lg_act: XBattleLogic = b_act[0]
		var a_act: XActor = b_act[1]
		var e_act: XEnemy = lg_act.enemies[0]
		e_act.immortal = true
		XXiaoyao.begin_action(lg_act, a_act, sk)
		var part1 := (60000.0 + a_act.atk * 170.0 + a_act.agi * 250.0) * (float(a_act.level) * 0.025) * (1.0 + float(a_act.skillMasteryLevel(XXiaoyao.SKILL_WANJIAN)))
		var tp_factor := 1.0 + a_act.tp * 0.001
		var cache_sig := XXiaoyao._cache_sig(a_act, e_act, part1, tp_factor)
		var act_meta: Dictionary = lg_act.get_meta("_xiaoyao_act")
		var tid := e_act.get_instance_id()
		var vals := {}
		vals[probe_key] = 12345.0
		vals[fail_key] = NAN
		act_meta.dmg_cache[tid] = {"sig": cache_sig, "reports": {}, "vals": vals}
		var br := XXiaoyao._resolve_batched(lg_act, a_act, sk, e_act, 6)
		var used_budget := int((act_meta.popups as Dictionary).get(tid, 0))
		var got_draws := lg_act._rule().draws
		var got_next := lg_act._rule().next_float("verify_nan_rollback")
		XXiaoyao.end_action(lg_act)
		if fail_idx == 0:
			check("p3_4_nan_rollback_at_0", int(br.done) == 0 and (br.logs as Array).is_empty() and got_draws == exp_draws and got_next == exp_next and used_budget == 0, {"done": br.done, "draws": [got_draws, exp_draws], "next": [got_next, exp_next], "budget": used_budget})
		else:
			check("p3_4_nan_rollback_mid", int(br.done) == fail_idx and used_budget == fail_idx and got_draws == exp_draws and got_next == exp_next, {"done": br.done, "expect": fail_idx, "draws": [got_draws, exp_draws], "next": [got_next, exp_next], "budget": used_budget})
	_reset_switches()


## 提取某目标在某段日志中的每段主伤害数组（合批条目从 extra_popups + shown.hp 还原每段伤害；逐段条目直接取 hp）
func _extract_target_hit_damages(logs: Array, target: XBattler) -> Array:
	var out := []
	for l in logs:
		if not (l is Dictionary) or str(l.get("type", "")) != "hit":
			continue
		if not is_same(l.get("target"), target):
			continue
		if int(l.get("combo_hits", 1)) > 1:
			for ep in l.get("extra_popups", []):
				out.append(float(ep[0]))
			out.append(float(l.get("shown", {}).get("hp", l.get("hp", 0.0))))
		else:
			out.append(float(l.get("hp", 0.0)))
	return out


## R2 P2-1：两敌夹具（A 走逐段、B 走合批），万剑归宗 times=4；whole 先为 B 写入伤害查表，
## A 在 target 第 1 段预约公共事件用 336 把 B 原地换成物抗不同的普通敌人（嘤嘤怪 1 phys 0.8 → 哥布林 9 phys 1.0）。
## 另验无可见记录的静默公共事件（ev 为空）同样作废外层行动伤害查表。
func _test_r2_ce_transform_invalidates_cache() -> void:
	var ce_table: Array = XDB.table("CommonEvents")
	var orig_ce_size := ce_table.size()
	var ce_transform_id := orig_ce_size
	ce_table.append({
		"id": ce_transform_id,
		"name": "test_t766_r2_transform_b",
		"trigger": 0,
		"switchId": 1,
		"list": [
			{"code": 336, "indent": 0, "parameters": [1, 9]},  # enemies[1] 嘤嘤怪(1) → 哥布林(9)
			{"code": 0, "indent": 0, "parameters": []},
		],
	})
	var ce_silent_id := orig_ce_size + 1
	ce_table.append({
		"id": ce_silent_id,
		"name": "test_t766_r2_silent_ce",
		"trigger": 0,
		"switchId": 1,
		"list": [
			{"code": 122, "indent": 0, "parameters": [999, 999, 0, 0, 766]},  # 仅改变量，无任何可播放记录
			{"code": 0, "indent": 0, "parameters": []},
		],
	})

	# (a) 真实 336 原地变身反例：比对变身后首个重用非零档位伤害、全 40 段伤害、B 最终 HP、伤害账与随机流
	var runs := {}
	for on in [false, true]:
		_set_all_xiaoyao(on)
		_reset_tianqi()
		var s := XState.new_game(int(XDB.plugin("Vitsuno_Difficulty").get("Init Difficulty ID", 2)), 1, [8])
		s.switches[2494] = true
		s.party.clear()
		s.battle_slots.clear()
		s.add_actor(ACTOR_ID)
		XState.current = s
		s.actor_max_level = 99
		var a := s.actor(ACTOR_ID)
		a.change_level_mv(99)
		var w := _fixed_weapon(WEAPON_LUXIAN)
		a.equips[0] = w
		a.keep_unequippable = true
		a.add_param(0, 1e12)
		a.param_mark_dirty()
		a.param_refresh()
		a.recover_all()
		var lg := _CETransformLogic.new()
		lg.setup(TROOP_3, s, XBattleRandom.create(SEED))
		lg.enemies.resize(2)  # 两敌夹具：A(嘤嘤怪 1) 与 B(嘤嘤怪 1)
		for e in lg.enemies:
			var p: Array = (e.data().params as Array).map(func(v): return float(v))
			p[0] = 1e15
			e.zq_ref = {"p": p, "k": 1.0}
			e.param_mark_dirty()
			e.param_refresh()
			e.recover_all()
		lg.troop_events()
		# 令 A 挂原生护盾走逐段，B 不挂护盾满足合批守卫
		lg.enemies[0].shield = 1e12
		lg.trigger_target = lg.enemies[0]
		lg.trigger_on_hit = 5
		lg.reserve_ce_id = ce_transform_id
		XStateEffects._reserves.clear()
		var sk := XDB.rec("Skills", 9926)
		var logs := lg.act(a, sk, lg.enemies[0])
		XStateEffects._reserves.clear()
		var sum := _summarize(lg, logs)
		var b_enemy: XEnemy = lg.enemies[1]
		var b_dmgs := _extract_target_hit_damages(logs, b_enemy)
		runs[on] = {
			"enemies": sum.enemies,
			"rec": sum.rec,
			"combo_hits": sum.combo_hits,
			"combo_hp": sum.combo_hp,
			"rng_next": sum.rng_next,
			"batch_calls": sum.batch_calls,
			"b_enemy_id": b_enemy.enemy_id,
			"b_hp": b_enemy.hp,
			"b_dmgs": b_dmgs,
			"cache_before_cp": lg.cache_size_before_cp,
			"cp_ev_count": lg.cp_ev_count,
		}

	var r_off: Dictionary = runs[false]
	var r_on: Dictionary = runs[true]
	# 用相同随机流推算 B 在 whole（4 段）与 target（40 段）的 (roll, crit) 档位，定位变身后首个重用非零档位
	var b_whole_dmgs_off: Array = (r_off.b_dmgs as Array).slice(0, 4)
	var b_target_dmgs_off: Array = (r_off.b_dmgs as Array).slice(4)
	var b_target_dmgs_on: Array = (r_on.b_dmgs as Array).slice(4)
	# 找出 whole 中非零伤害在 target 中按比例（哥布林 1.0 / 嘤嘤怪 0.8 = 1.25）对应的首个重用非零档位
	var first_reused := -1
	var whole_matched_old := 0.0
	for ti in b_target_dmgs_off.size():
		var dv := float(b_target_dmgs_off[ti])
		if dv <= 0.0:
			continue
		for wv in b_whole_dmgs_off:
			var wf := float(wv)
			if wf > 0.0 and absf(dv - wf * 1.25) <= maxf(1.0, dv * 1e-4):
				first_reused = ti
				whole_matched_old = wf
				break
		if first_reused >= 0:
			break
	check("r2_p2_1_336_transformed_and_batched", int(r_on.b_enemy_id) == 9 and int(r_off.b_enemy_id) == 9 and int(r_on.batch_calls) >= 2 and int(r_on.cache_before_cp) >= 1, {"on_id": r_on.b_enemy_id, "calls": r_on.batch_calls, "cache_before": r_on.cache_before_cp})
	check("r2_p2_1_336_first_reused_bucket_exact", first_reused >= 0 and b_target_dmgs_on.size() == 40 and b_target_dmgs_off.size() == 40 and float(b_target_dmgs_on[first_reused]) == float(b_target_dmgs_off[first_reused]) and float(b_target_dmgs_on[first_reused]) != whole_matched_old, {"idx": first_reused, "old_whole": whole_matched_old, "off": b_target_dmgs_off[first_reused] if first_reused >= 0 else -1.0, "on": b_target_dmgs_on[first_reused] if first_reused >= 0 else -1.0})
	check("r2_p2_1_336_b_hp_and_ledger_exact", r_on.b_hp == r_off.b_hp and r_on.rec == r_off.rec and r_on.enemies == r_off.enemies and r_on.combo_hits == r_off.combo_hits and is_equal_approx(float(r_on.combo_hp), float(r_off.combo_hp)) and r_on.rng_next == r_off.rng_next and b_target_dmgs_on == b_target_dmgs_off, {"b_hp": [r_off.b_hp, r_on.b_hp], "rec": [r_off.rec, r_on.rec], "rng": [r_off.rng_next, r_on.rng_next]})

	# (b) 静默公共事件（ev 为空，无任何可播放记录）：往 B 缓存写入毒化哨兵值后触发静默 CE，验证查表仍被清空且 B 伤害与逐段一致
	var silent_runs := {}
	for on in [false, true]:
		_set_all_xiaoyao(on)
		_reset_tianqi()
		var s := XState.new_game(int(XDB.plugin("Vitsuno_Difficulty").get("Init Difficulty ID", 2)), 1, [8])
		s.switches[2494] = true
		s.party.clear()
		s.battle_slots.clear()
		s.add_actor(ACTOR_ID)
		XState.current = s
		s.actor_max_level = 99
		var a := s.actor(ACTOR_ID)
		a.change_level_mv(99)
		a.equips[0] = _fixed_weapon(WEAPON_LUXIAN)
		a.keep_unequippable = true
		a.add_param(0, 1e12)
		a.param_mark_dirty()
		a.param_refresh()
		a.recover_all()
		var lg := _CETransformLogic.new()
		lg.setup(TROOP_3, s, XBattleRandom.create(SEED))
		lg.enemies.resize(2)
		for e in lg.enemies:
			var p: Array = (e.data().params as Array).map(func(v): return float(v))
			p[0] = 1e15
			e.zq_ref = {"p": p, "k": 1.0}
			e.param_mark_dirty()
			e.param_refresh()
			e.recover_all()
		lg.troop_events()
		lg.enemies[0].shield = 1e12
		lg.trigger_target = lg.enemies[0]
		lg.trigger_on_hit = 5
		lg.reserve_ce_id = ce_silent_id
		if on:
			lg.poison_cache_target = lg.enemies[1]
		XStateEffects._reserves.clear()
		var logs := lg.act(a, XDB.rec("Skills", 9926), lg.enemies[0])
		XStateEffects._reserves.clear()
		var sum := _summarize(lg, logs)
		silent_runs[on] = {"enemies": sum.enemies, "rec": sum.rec, "cp_ev_count": lg.cp_ev_count, "var999": s.variable(999), "batch_calls": sum.batch_calls}
	check("r2_p2_1_silent_ce_invalidates_cache", int(silent_runs[true].cp_ev_count) == 0 and float(silent_runs[true].var999) == 766.0 and int(silent_runs[true].batch_calls) >= 2 and silent_runs[true].enemies == silent_runs[false].enemies and silent_runs[true].rec == silent_runs[false].rec, silent_runs)

	ce_table.resize(orig_ce_size)
	_reset_switches()


## R2 P2-2：同一紧凑分片内多次反击画面逐帧验证（两位反击者各有可见横幅播报，且第二次反击在前一次反击动画等待完成后才开始）
func _test_r2_multi_counter_visual() -> void:
	_reset_switches()
	_reset_tianqi()
	var prev_anim := XConfig.flag("CombatSkillAnimation")
	var prev_speed := XConfig.battle_speed()
	var prev_cam := XConfig.flag("battleCamera")
	XConfig.set_flag("CombatSkillAnimation", true)
	XConfig.set_flag("battleCamera", false)
	XConfig.set_battle_speed(4)
	for anim in XDB.table("Animations"):
		if anim is Dictionary:
			for tm in anim.get("timings", []):
				tm.erase("se")

	var s := XState.new_game(int(XDB.plugin("Vitsuno_Difficulty").get("Init Difficulty ID", 2)), 1, [8])
	s.switches[2494] = true
	s.party.clear()
	s.battle_slots.clear()
	s.add_actor(ACTOR_ID)
	XState.current = s
	s.actor_max_level = 99
	var a := s.actor(ACTOR_ID)
	a.change_level_mv(99)
	a.add_param(0, 1e12)
	a.param_mark_dirty()
	a.param_refresh()
	a.recover_all()

	var scene := _QuietBattle.new()
	scene.setup(TROOP_3, true, false, {})
	add_child(scene)
	await get_tree().physics_frame

	var lg := scene.logic
	# 保留前 2 只敌人（嘤嘤怪Ａ、嘤嘤怪Ｂ）参与战斗，第 3 只隐藏不进目标表
	lg.enemies[2].hidden = true
	for i in 2:
		var e: XEnemy = lg.enemies[i]
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] = 1e15
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()
		e.add_state(2567)  # 界王拳：cnt +0.5，无副作用脚本
	var foe_a: XEnemy = lg.enemies[0]
	var foe_b: XEnemy = lg.enemies[1]

	# 非必中物理变体（精简到 target 每敌 2 段，避免测试跑过长同时保证 A、B 在同一条紧凑 ACTION EFFECT 下各自反击）
	var sk := XDB.rec("Skills", 9926).duplicate(true)
	sk["hitType"] = 1
	var state_tbl: Array = XDB.table("States")
	var orig_st_size := state_tbl.size()
	var cnt_state_id := orig_st_size
	state_tbl.append({
		"id": cnt_state_id,
		"name": "测试满反击",
		"traits": [{"code": 22, "dataId": 6, "value": 1.0}],
		"note": "",
		"meta": {},
		"iconIndex": 0,
		"restriction": 0,
		"autoRemovalTiming": 0,
		"removeAtBattleEnd": true,
	})
	foe_a.add_state(cnt_state_id)
	foe_b.add_state(cnt_state_id)
	# 用真实万剑归宗 target 结构（前 2 条 ACTION EFFECT，保证 A、B 均落在同一条紧凑分片 ACTION EFFECT 中）
	sk.yepSeq = sk.yepSeq.duplicate(true)
	sk.yepSeq["target"] = [
		["motion chant", ["user"]],
		["Animation 1035", ["target"]],
		["wait", ["30"]],
		["action effect", []],
		["wait", ["20"]],
		["action effect", []],
		["end", []],
	]

	var logs := lg.execute(a, sk, foe_a, true)
	# 找到 target 段的唯一紧凑 ACTION EFFECT，确认 A 与 B 的 counter 均落在同一条指令下
	var seq_start := -1
	var target_phase_idx := -1
	var seq_end := -1
	for idx in logs.size():
		var x = logs[idx]
		if not (x is Dictionary):
			continue
		if seq_start < 0 and x.get("type") == "seq_phase":
			seq_start = idx
		if x.get("type") == "seq_phase" and x.get("phase") == "target":
			target_phase_idx = idx
		if x.get("type") == "seq_end":
			seq_end = idx
			break
	var target_eff_indices := []
	var target_counters := []
	for idx in range(target_phase_idx + 1, seq_end):
		var x = logs[idx]
		if x is Dictionary and x.get("type") == "seq_phase":
			break
		if x is Dictionary and x.get("type") == "seq" and x.get("name") == "ACTION EFFECT":
			target_eff_indices.append(idx)
		elif x is Dictionary and x.get("type") == "counter":
			target_counters.append(x.user)
	var both_in_same_chunk := target_eff_indices.size() == 1 and target_counters.has(foe_a) and target_counters.has(foe_b)
	check("r2_p2_2_counters_in_same_compact_chunk", both_in_same_chunk, {"eff_count": target_eff_indices.size(), "counters": target_counters.size()})

	# 逐帧播放 target 段，检查两位反击者各有可见播报且所有反击动画与播报先后严格不重叠，
	# 并同步统计 after_hit 反击拆段前后 pushBaseLine / popBaseLine 数量完全相等且无基线栈下溢（R3 P3-1）
	var target_end := seq_end
	for idx in range(target_phase_idx + 1, seq_end):
		if logs[idx] is Dictionary and logs[idx].get("type") == "seq_phase":
			target_end = idx
			break
	var play_entries := logs.slice(target_phase_idx, target_end)
	play_entries.append({"type": "seq_end"})
	# 提取同一批真实 after_hit 反击结果，计算拆段前（直接 _play_results）的 pushBaseLine / popBaseLine 数量
	var raw_target_results := []
	if target_eff_indices.size() == 1:
		var ridx := int(target_eff_indices[0]) + 1
		while ridx < target_end and not str(logs[ridx].get("type", "")).begins_with("seq"):
			raw_target_results.append(logs[ridx])
			ridx += 1
	var after_hit_cnt := raw_target_results.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "counter" and bool(x.get("after_hit", false))).size()
	var pre_player := XSequencePlayer.create(scene, logs[seq_start - 1], [])
	pre_player._play_results(raw_target_results)
	var pre_push := pre_player.methods.filter(func(m): return str(m[0]) == "pushBaseLine").size()
	var pre_pop := pre_player.methods.filter(func(m): return str(m[0]) == "popBaseLine").size()
	var banner_a: String = str(XDB.system().terms.messages.counterAttack).replace("%1", foe_a.display_name())
	var banner_b: String = str(XDB.system().terms.messages.counterAttack).replace("%1", foe_b.display_name())
	var a_banner_frames := []
	var b_banner_frames := []
	var anim_windows := {}  # anim instance_id -> {"start": int, "end": int, "banner": String}
	var anim_order := []
	var saw_st := {"eff": false}
	var player := _BaseLineCountingPlayer.new()
	player.scene = scene
	player.user = logs[seq_start - 1].user
	player.skill = logs[seq_start - 1].skill
	player.entries = play_entries
	player.on_frame = func(p: XSequencePlayer):
		if not saw_st.eff and p.cmds.any(func(c): return str(c[1]) == "ACTION EFFECT"):
			saw_st.eff = true
		if not saw_st.eff:
			return
		var cur_banner := str(scene._log_lines[0].text) if not scene._log_lines.is_empty() else ""
		if cur_banner == banner_a:
			a_banner_frames.append(p.frame)
		elif cur_banner == banner_b:
			b_banner_frames.append(p.frame)
		for anim_node in p.anims:
			if is_instance_valid(anim_node) and anim_node.is_inside_tree() and anim_node.target == scene.sprites[a]:
				var aid: int = anim_node.get_instance_id()
				if not anim_windows.has(aid):
					anim_windows[aid] = {"start": p.frame, "end": p.frame, "banner": cur_banner}
					anim_order.append(aid)
				else:
					anim_windows[aid].end = p.frame
	await player.play()
	check("r3_p3_1_after_hit_split_baseline_balanced",
		after_hit_cnt >= 2 and pre_push > 0 and pre_push == pre_pop
		and player.push_count == player.pop_count and player.push_count == pre_push and player.pop_count == pre_pop
		and player.underflow == 0 and player.base_lines.is_empty(),
		{"after_hit": after_hit_cnt, "pre": [pre_push, pre_pop], "post": [player.push_count, player.pop_count], "underflow": player.underflow, "left": player.base_lines.size()})

	# R3 P2：关 COMPACT_SEQ 时，即使带 split_reactions 标记也不拆段（直接回原版行为）
	XXiaoyao.COMPACT_SEQ = false
	var off_player := XSequencePlayer.create(scene, logs[seq_start - 1], play_entries)
	var off_anim_starts := {}
	var off_st := {"eff": false}
	off_player.on_frame = func(p: XSequencePlayer):
		if not off_st.eff and p.cmds.any(func(c): return str(c[1]) == "ACTION EFFECT"):
			off_st.eff = true
		if not off_st.eff:
			return
		for anim_node in p.anims:
			if is_instance_valid(anim_node) and anim_node.is_inside_tree() and anim_node.target == scene.sprites[a]:
				var aid: int = anim_node.get_instance_id()
				if not off_anim_starts.has(aid):
					off_anim_starts[aid] = p.frame
	await off_player.play()
	var off_start_vals: Array = off_anim_starts.values()
	var off_all_same := off_start_vals.size() == target_counters.size() and off_start_vals.size() >= 2 \
		and off_start_vals.all(func(fr): return int(fr) == int(off_start_vals[0]))
	check("r3_p2_compact_seq_off_no_split", off_all_same, {"starts": off_start_vals, "expect_cnt": target_counters.size()})
	XXiaoyao.COMPACT_SEQ = true

	var non_overlapping := anim_order.size() == target_counters.size() and anim_order.size() >= 2
	for k in range(1, anim_order.size()):
		var prev_w: Dictionary = anim_windows[anim_order[k - 1]]
		var cur_w: Dictionary = anim_windows[anim_order[k]]
		if int(cur_w.start) <= int(prev_w.end):
			non_overlapping = false
			break
	var first_a_win: Dictionary = {}
	var first_b_win: Dictionary = {}
	for aid in anim_order:
		var w: Dictionary = anim_windows[aid]
		if first_a_win.is_empty() and str(w.banner) == banner_a:
			first_a_win = w
		elif not first_a_win.is_empty() and first_b_win.is_empty() and str(w.banner) == banner_b:
			first_b_win = w
			break
	var b_after_a := not first_a_win.is_empty() and not first_b_win.is_empty() \
		and not a_banner_frames.is_empty() and not b_banner_frames.is_empty() \
		and int(b_banner_frames[0]) > int(first_a_win.end) \
		and int(first_b_win.start) > int(first_a_win.end)
	check("r2_p2_2_both_counters_visible_banners", not a_banner_frames.is_empty() and not b_banner_frames.is_empty(), {"a_frames": a_banner_frames.size(), "b_frames": b_banner_frames.size(), "banners": [banner_a, banner_b]})
	check("r2_p2_2_counters_sequential_no_overlap", non_overlapping and b_after_a, {"anim_count": anim_order.size(), "expect": target_counters.size(), "first_a": first_a_win, "first_b": first_b_win, "b_banner_first": b_banner_frames[0] if not b_banner_frames.is_empty() else -1})

	# 另验非 after_hit 连续两次反击拆段下标（旧源 COUNTER_AFTER_HIT=false 路径）
	var synth := [
		{"type": "counter", "user": foe_a, "target": a},
		{"type": "hit", "user": foe_a, "target": a, "counter": true},
		{"type": "counter", "user": foe_b, "target": a},
		{"type": "hit", "user": foe_b, "target": a, "counter": true},
	]
	check("r2_p2_2_split_non_after_hit", XSequencePlayer._split_before_next_reaction(synth) == 2, XSequencePlayer._split_before_next_reaction(synth))

	state_tbl.resize(orig_st_size)
	scene.queue_free()
	for sp in XSound._players:
		if is_instance_valid(sp):
			sp.stop()
	XConfig.set_flag("CombatSkillAnimation", prev_anim)
	XConfig.set_flag("battleCamera", prev_cam)
	XConfig.set_battle_speed(prev_speed)
	_reset_switches()


## R3 P2：非李逍遥全体技能（1 号角色 160 万剑诀、Troop 2 两敌满反击、4 倍速）两次反击动画同一帧开始，且天启篇不标 split_reactions
func _test_r3_non_xiaoyao_counter_same_frame() -> void:
	_reset_switches()
	_reset_tianqi()
	var prev_anim := XConfig.flag("CombatSkillAnimation")
	var prev_speed := XConfig.battle_speed()
	var prev_cam := XConfig.flag("battleCamera")
	XConfig.set_flag("CombatSkillAnimation", true)
	XConfig.set_flag("battleCamera", false)
	XConfig.set_battle_speed(1)  # 4 倍速
	for anim in XDB.table("Animations"):
		if anim is Dictionary:
			for tm in anim.get("timings", []):
				tm.erase("se")

	var s := XState.new_game(int(XDB.plugin("Vitsuno_Difficulty").get("Init Difficulty ID", 2)), 1, [8])
	s.switches[2494] = true
	s.party.clear()
	s.battle_slots.clear()
	s.add_actor(1)
	XState.current = s
	s.actor_max_level = 99
	var a1 := s.actor(1)
	a1.change_level_mv(99)
	a1.add_param(0, 1e12)
	a1.param_mark_dirty()
	a1.param_refresh()
	a1.recover_all()

	var scene := _QuietBattle.new()
	scene.setup(TROOP_3, true, false, {})
	add_child(scene)
	await get_tree().physics_frame

	var lg := scene.logic
	lg.enemies[2].hidden = true
	var state_tbl: Array = XDB.table("States")
	var orig_st_size := state_tbl.size()
	var cnt_state_id := orig_st_size
	state_tbl.append({
		"id": cnt_state_id,
		"name": "测试满反击R3",
		"traits": [{"code": 22, "dataId": 6, "value": 1.0}],
		"note": "",
		"meta": {},
		"iconIndex": 0,
		"restriction": 0,
		"autoRemovalTiming": 0,
		"removeAtBattleEnd": true,
	})
	for i in 2:
		var e: XEnemy = lg.enemies[i]
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] = 1e15
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()
		e.add_state(cnt_state_id)

	var sk160 := XDB.rec("Skills", 160)
	var logs := lg.execute(a1, sk160, lg.enemies[0], true)
	var seq_start := -1
	var whole_phase_idx := -1
	var target_phase_idx := -1
	var seq_end := -1
	for idx in logs.size():
		var x = logs[idx]
		if not (x is Dictionary):
			continue
		if seq_start < 0 and x.get("type") == "seq_phase":
			seq_start = idx
		if x.get("type") == "seq_phase" and x.get("phase") == "whole":
			whole_phase_idx = idx
		if x.get("type") == "seq_phase" and x.get("phase") == "target":
			target_phase_idx = idx
		if x.get("type") == "seq_end":
			seq_end = idx
			break
	var whole_eff_flagged := false
	var whole_counter_cnt := 0
	for idx in range(whole_phase_idx + 1, target_phase_idx):
		var x = logs[idx]
		if x is Dictionary and x.get("type") == "seq" and x.get("name") == "ACTION EFFECT":
			if bool(x.get("split_reactions", false)):
				whole_eff_flagged = true
		elif x is Dictionary and x.get("type") == "counter":
			whole_counter_cnt += 1
	check("r3_p2_non_xiaoyao_160_whole_two_counters", not whole_eff_flagged and whole_counter_cnt == 2,
		{"flagged": whole_eff_flagged, "counters": whole_counter_cnt})

	# 逐帧播放整段，捕捉 whole 阶段 ACTION EFFECT 触发的两次反击动画开始帧（同时验真 4 倍速 speed=1 与默认速 speed=4 对齐报告第 134 帧）
	var play_entries := logs.slice(seq_start, seq_end + 1)
	for spd in [1, 4]:
		XConfig.set_battle_speed(spd)
		var player := XSequencePlayer.create(scene, logs[seq_start - 1], play_entries)
		var whole_counter_starts := []
		var seen_anims := {}
		var st := {"in_whole_eff": false, "left_whole": false}
		player.on_frame = func(p: XSequencePlayer):
			if not st.left_whole and p.phase == "actionTargetList":
				st.left_whole = true
			if not st.in_whole_eff and not st.left_whole and p.cmds.any(func(c): return str(c[1]) == "ACTION EFFECT"):
				st.in_whole_eff = true
			if not st.in_whole_eff or st.left_whole:
				return
			for anim_node in p.anims:
				if is_instance_valid(anim_node) and anim_node.is_inside_tree() and anim_node.target == scene.sprites[a1]:
					var aid: int = anim_node.get_instance_id()
					if not seen_anims.has(aid):
						seen_anims[aid] = true
						whole_counter_starts.append(p.frame)
		await player.play()
		check("r3_p2_non_xiaoyao_160_counters_same_frame_spd%d" % spd,
			whole_counter_starts.size() == 2 and int(whole_counter_starts[0]) == int(whole_counter_starts[1]),
			{"spd": spd, "starts": whole_counter_starts, "total_frames": player.frame})

	# 另验天启篇李逍遥紧凑分片不标 split_reactions（天启篇回到拆段前行为）
	var btq := _make_battle(true, TROOP_3, WEAPON_LUXIAN, 2, 1e12)
	var ltq: XBattleLogic = btq[0]
	var tq_logs := ltq.act(btq[1], XDB.rec("Skills", 10753), ltq.enemies[0])
	var tq_flagged := tq_logs.filter(func(x): return x is Dictionary and bool(x.get("split_reactions", false))).size()
	check("r3_p2_tianqi_no_split_reactions", tq_flagged == 0, tq_flagged)
	_reset_tianqi()

	state_tbl.resize(orig_st_size)
	scene.queue_free()
	for sp in XSound._players:
		if is_instance_valid(sp):
			sp.stop()
	XConfig.set_flag("CombatSkillAnimation", prev_anim)
	XConfig.set_flag("battleCamera", prev_cam)
	XConfig.set_battle_speed(prev_speed)
	_reset_switches()
