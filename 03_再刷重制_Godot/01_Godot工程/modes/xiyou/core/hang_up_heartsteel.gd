class_name XHangUpHeartsteel
extends RefCounted
## 西游档挂机叠钢模式核心规则（T776，D341）：仅西游档生效，天启篇零改动。
## - 遇敌筛选：在当前区域过滤后的合法遇敌表（正抽签权重）中按初始可见成员最高心钢叠层权重筛出子集，单次精准抽签，
##   覆盖定向遇怪；普通全 1 区域交回原规则；纯 0 区域在启动前拒绝。
## - 战斗接管：仅随机遇敌且启动时叠钢挂机有效时捕获本场快照 logic.heartsteel_hangup。
##   全场持续拍钢直至全歼（无单场次数/总回合上限）；全体我方主动指令限定为巨人吞噬、防御与经验证无伤害派生的
##   治疗/复活；佩戴者冷却回合与混乱时严禁改打普攻。
## - 进度与退场：分别跟踪命中入账与完整冷却周期后的高水位击杀进度（存活敌人数、总血盾 HP+Shield、首次变身形态）。
##   连续 NO_PROGRESS_CYCLES 个完整周期无实质下降（如物理吸收、高回复、重复破盾回满、无限落空）或全队已无可用佩戴者且
##   无复活手段时，触发一次性非胜利安全退场（停挂、清本场账、提示原因、不重新拉战）。

const NO_PROGRESS_CYCLES := 3
const HEAL_WEARER_HP_RATE := 0.6
const HEAL_ALLY_HP_RATE := 0.4
const LOTUS_SKILL_ID := 7303

## 玩家可见文字（不含「权重」与每日上限）
const OPTION_NAME := "叠钢模式"
const OPTION_DESC := "专为心之钢与杰作利维坦优化的挂机模式。开启后将优先遭遇本区域更适合叠层的敌人，由佩戴者在冷却就绪时持续施放「巨人吞噬」直至全歼，其余队友稳守保人。该模式下不触发逃跑，也不产出常规掉落、经验与金币。"
const ERR_NO_WEARER := "当前出战队伍没有存活的心之钢或杰作利维坦佩戴者，无法开启叠钢模式。"
const ERR_NO_TARGET := "当前区域没有可叠层的敌人，无法开启叠钢模式。"
const WARN_LOW_AREA := "当前区域仅有普通敌人，每场叠层较少；建议前往首领或未知存在出没区域，并配合「步步遇敌」提升效率。"
const EXIT_NO_PROGRESS := "连续多回合未能削减敌人生命或护盾（可能存在物理吸收、高回复或免疫），叠钢模式已自动停止。"
const EXIT_NO_WEARER := "出战队伍已无可用的心之钢或杰作利维坦佩戴者，叠钢模式已自动停止。"

const UNSAFE_NOTE_MARKERS := ["<Custom Action", "<Before Eval>", "<After Eval>", "<Custom Apply", "queueForceAction"]


## 本场战斗是否处于叠钢模式快照
static func active_battle(logic) -> bool:
	return logic != null and bool(logic.heartsteel_hangup)


## 本场是否需要屏蔽我方非巨人吞噬的独立出伤来源（璇、屠苏、云裳、反击/反射、甚尔、饿狼、种族派生）
static func suppress_party_offense(logic) -> bool:
	return active_battle(logic)


# ---- 区域遇敌筛选与启动前校验 ----

## 敌群初始可见成员的最高心钢叠层权重（敌群 1 照 XHeartsteel.enemy_weight 口径归零）
static func troop_initial_weight(troop_id: int) -> int:
	if troop_id <= 0 or troop_id == 1:
		return 0
	var troop: Dictionary = XDB.rec("Troops", troop_id)
	var best := 0
	for m in troop.get("members", []):
		if bool(m.get("hidden", false)):
			continue
		var enemy_rec: Dictionary = XDB.rec("Enemies", int(m.get("enemyId", 0)))
		if enemy_rec.is_empty():
			continue
		best = maxi(best, XHeartsteel.name_weight_text(str(enemy_rec.get("name", ""))))
	return best


## 按地图区域过滤遇敌表（同 XMapScene._encounter）
static func region_encounter_list(map_data: Dictionary, region: int) -> Array:
	var raw: Array = map_data.get("encounterList", [])
	return raw.filter(func(en):
		var rs: Array = en.get("regionSet", [])
		return rs.is_empty() or rs.has(float(region)) or rs.has(region))


## 统计当前区域合法遇敌项（正抽签权重）的叠层权重极值
static func region_weight_stats(list: Array) -> Dictionary:
	var max_w := -1
	var min_w := 999999
	var live := 0
	for en in list:
		if int(en.get("weight", 0)) <= 0:
			continue
		var w := troop_initial_weight(int(en.get("troopId", 0)))
		max_w = maxi(max_w, w)
		min_w = mini(min_w, w)
		live += 1
	return {"live": live, "max_w": max_w if live > 0 else 0, "min_w": min_w if live > 0 else 0}


## 在已按区域过滤的遇敌表中独立抽签：
## - 仅看正抽签权重与初始可见成员叠层权重；
## - 全为普通权重 1（max_w == 1 且 min_w == 1）或无合法正叠层权重（max_w <= 0）返回 -1（交回原遇敌规则）；
## - 高权重区域或混有 0 权重区域，在 w == max_w 子集内按缩小后总抽签权重单次精准抽签直接返回，不走定向遇怪。
static func pick_encounter_troop(list: Array, rng) -> int:
	if list.is_empty() or rng == null:
		return -1
	var stats := region_weight_stats(list)
	var max_w := int(stats.max_w)
	var min_w := int(stats.min_w)
	if max_w <= 0 or (max_w == 1 and min_w == 1):
		return -1
	var picked := []
	var sub_total := 0
	for en in list:
		var ew := int(en.get("weight", 0))
		if ew <= 0:
			continue
		if troop_initial_weight(int(en.get("troopId", 0))) == max_w:
			picked.append(en)
			sub_total += ew
	if picked.is_empty() or sub_total <= 0:
		return -1
	var roll := int(rng.next_int_inclusive(0, sub_total - 1, "heartsteel_encounter_troop"))
	for en in picked:
		roll -= int(en.get("weight", 0))
		if roll < 0:
			return int(en.get("troopId", 0))
	return int(picked.back().get("troopId", 0))


## 启动挂机前校验（基于「西游档可用且设置开启」，不要求已经处于挂机态）
static func preflight_start(s: XState, map_data: Dictionary, region: int) -> Dictionary:
	if not XHangUp.heartsteel_mode_configured(s):
		return {"ok": true, "error": "", "warn": ""}
	var has_wearer := false
	for a in s.battle_members():
		if a.is_alive() and not XHeartsteel.gear(a).is_empty():
			has_wearer = true
			break
	if not has_wearer:
		return {"ok": false, "error": ERR_NO_WEARER, "warn": ""}
	var stats := region_weight_stats(region_encounter_list(map_data, region))
	if int(stats.max_w) <= 0:
		return {"ok": false, "error": ERR_NO_TARGET, "warn": ""}
	if int(stats.max_w) == 1:
		return {"ok": true, "error": "", "warn": WARN_LOW_AREA}
	return {"ok": true, "error": "", "warn": ""}


# ---- 只读估伤与目标选择 ----

## 估算佩戴者用巨人吞噬打目标 e 的有效伤害（只读、零随机数，复用官方 XDamage.preview_hit 完整乘区链）：
## 返回 > 0 表示可有效压血；返回 < 0 表示敌人会吸收回血；返回 0 表示免疫、被减伤归零或无净伤。
static func estimate_damage(a: XActor, skill: Dictionary, e: XEnemy, logic = null) -> float:
	if a == null or e == null or skill.is_empty():
		return 0.0
	var base := XHeartsteel.ai_damage(a, e, int(skill.get("id", 0)))
	var opts := {"rawValue": base, "critical": false}
	if logic != null:
		opts["vars"] = logic.vars()
		opts["battleRound"] = logic.turn
	var v := XDamage.preview_hit(skill, a, e, opts)
	if v <= 0.0:
		var elems := XDamage.action_elements(skill, a)
		if not elems.is_empty() and elems.all(func(el): return e.element_rate(int(el)) < 0.0):
			return minf(v, -1.0)
	return v


## 为佩戴者挑本次巨人吞噬目标：
## 1. 优先存活、可见、可伤（估伤 > 0）且叠层权重 > 0 的敌人（权重降序 → 估伤降序 → 槽位升序）；
## 2. 若无高权重可伤敌，改打可伤的零权重活敌推进终局（估伤降序）；
## 3. 若全部活敌均不可伤：全为吸收（估伤 < 0）时返回 null（不帮敌人回血，由其他佩戴者处理或无进展退场）；
##    若存在非吸收的 0 估伤敌，按权重降序返回交由周期无进展兜底。
static func pick_target(logic, a: XActor, skill: Dictionary) -> XEnemy:
	var best_pos: XEnemy = null
	var best_pos_w := -1
	var best_pos_dmg := -1.0
	var best_zero_pos: XEnemy = null
	var best_zero_dmg := -1.0
	var best_neutral: XEnemy = null
	var best_neutral_w := -1
	for e in logic.enemies:
		if not (e is XEnemy) or not e.is_alive() or e.hidden:
			continue
		var w := XHeartsteel.enemy_weight(logic, e)
		var est := estimate_damage(a, skill, e, logic)
		if est > 0.0:
			if w > 0:
				if best_pos == null or w > best_pos_w or (w == best_pos_w and est > best_pos_dmg):
					best_pos = e
					best_pos_w = w
					best_pos_dmg = est
			else:
				if best_zero_pos == null or est > best_zero_dmg:
					best_zero_pos = e
					best_zero_dmg = est
		elif est == 0.0:
			if best_neutral == null or w > best_neutral_w:
				best_neutral = e
				best_neutral_w = w
	if best_pos != null:
		return best_pos
	if best_zero_pos != null:
		return best_zero_pos
	return best_neutral


# ---- 安全保命技能筛选与全体我方主动决策 ----

static func _skill_base_safe(logic, a: XActor, sk: Dictionary) -> bool:
	if sk.is_empty() or XBattleLogic.is_item(sk):
		return false
	var sid := int(sk.get("id", 0))
	if sid <= XBattleLogic.GUARD_SKILL or sid == LOTUS_SKILL_ID:
		return false
	if not logic.can_use(a, sk):
		return false
	var dtype := int(sk.get("damage", {}).get("type", 0))
	if not dtype in [0, 3]:
		return false
	if not XBattleLogic.change_to_conditions(sk).is_empty():
		return false
	if not XBattleLogic.after_eval_force_of(sk).is_empty():
		return false
	if not XBattleLogic.target_eval(sk).is_empty():
		return false
	var note := str(sk.get("note", ""))
	for marker in UNSAFE_NOTE_MARKERS:
		if note.findn(marker) >= 0:
			return false
	return true


static func _is_revive_skill_shape(sk: Dictionary) -> bool:
	if sk.is_empty() or XBattleLogic.is_item(sk):
		return false
	var sid := int(sk.get("id", 0))
	if sid <= XBattleLogic.GUARD_SKILL or sid == LOTUS_SKILL_ID:
		return false
	var scope := int(sk.get("scope", 0))
	if not scope in [9, 10]:
		return false
	var dtype := int(sk.get("damage", {}).get("type", 0))
	if not dtype in [0, 3]:
		return false
	if not XBattleLogic.change_to_conditions(sk).is_empty() or not XBattleLogic.after_eval_force_of(sk).is_empty():
		return false
	var note := str(sk.get("note", ""))
	for marker in UNSAFE_NOTE_MARKERS:
		if note.findn(marker) >= 0:
			return false
	if dtype == 3:
		return true
	for ef in sk.get("effects", []):
		if int(ef.get("code", 0)) == 22 and int(ef.get("dataId", 0)) == 1:
			return true
	return false


static func _has_real_heal_effect(sk: Dictionary) -> bool:
	if int(sk.get("damage", {}).get("type", 0)) == 3:
		return true
	for ef in sk.get("effects", []):
		if int(ef.get("code", 0)) == 11 and (float(ef.get("value1", 0.0)) > 0.0 or float(ef.get("value2", 0.0)) > 0.0):
			return true
	return false


static func _targets_safe_for_ally(logic, a: XActor, sk: Dictionary, target: XActor) -> bool:
	var ts: Array = logic.targets_for(a, sk, target, false)
	if ts.is_empty() or not ts.has(target):
		return false
	for t in ts:
		if not (t is XActor):
			return false
	return true


static func _safe_revive_action(logic, a: XActor, dead_wearers: Array) -> Array:
	if dead_wearers.is_empty():
		return []
	var target: XActor = dead_wearers[0]
	for sk in logic.battle_skills(a):
		if not _is_revive_skill_shape(sk) or not _skill_base_safe(logic, a, sk):
			continue
		if _targets_safe_for_ally(logic, a, sk, target):
			return [sk, target]
	return []


static func _safe_heal_action(logic, a: XActor, target: XActor) -> Array:
	if target == null or not target.is_alive():
		return []
	for sk in logic.battle_skills(a):
		var scope := int(sk.get("scope", 0))
		if not scope in [7, 8, 11]:
			continue
		if scope == 11 and not is_same(target, a):
			continue
		if not _has_real_heal_effect(sk) or not _skill_base_safe(logic, a, sk):
			continue
		if _targets_safe_for_ally(logic, a, sk, target):
			return [sk, target]
	return []


static func _guard_or_skip(logic, a: XActor) -> Array:
	var grd := XDB.rec("Skills", XBattleLogic.GUARD_SKILL)
	if not grd.is_empty() and logic.can_use(a, grd):
		return [grd, null]
	return [null, null]


## 叠钢模式全体我方主动行动决策（接在 auto_battle_action 最开头）
static func decide_actor_action(logic, a: XActor) -> Array:
	if not active_battle(logic) or a == null:
		return []
	if not logic.can_move(a):
		return [null, null]
	# 混乱类状态绝不透传原 AI（避免普攻或执行层混乱改目标误伤），改安全防御或跳过
	if XConfusion.confused(a):
		return _guard_or_skip(logic, a)
	# 佩戴者：完整校验 can_use（覆冷却、封印、武具态、消耗等），就绪且有合法目标时必拍巨人吞噬
	var g := XHeartsteel.gear(a)
	if not g.is_empty():
		var sk := XDB.rec("Skills", XHeartsteel.skill_for(g))
		if not sk.is_empty() and logic.can_use(a, sk):
			var target := pick_target(logic, a, sk)
			if target != null:
				return [sk, target]
	# 冷却回合佩戴者 & 非佩戴者队友：复活阵亡佩戴者 → 治疗危急佩戴者/队友 → 防御/跳过
	var dead_wearers := []
	var hurt_wearer: XActor = null
	var hurt_wearer_rate := HEAL_WEARER_HP_RATE
	var hurt_ally: XActor = null
	var hurt_ally_rate := HEAL_ALLY_HP_RATE
	for m in logic.actors:
		if not (m is XActor):
			continue
		var act: XActor = m
		var is_w := not XHeartsteel.gear(act).is_empty()
		if act.is_dead():
			if is_w:
				dead_wearers.append(act)
		else:
			var r: float = act.hp_rate()
			if is_w and r < hurt_wearer_rate:
				hurt_wearer_rate = r
				hurt_wearer = act
			if r < hurt_ally_rate:
				hurt_ally_rate = r
				hurt_ally = act
	var rev := _safe_revive_action(logic, a, dead_wearers)
	if not rev.is_empty():
		return rev
	if hurt_wearer != null:
		var hw := _safe_heal_action(logic, a, hurt_wearer)
		if not hw.is_empty():
			return hw
	if hurt_ally != null:
		var ha := _safe_heal_action(logic, a, hurt_ally)
		if not ha.is_empty():
			return ha
	return _guard_or_skip(logic, a)


# ---- 周期击杀进度跟踪与无进展退场 ----

static func _visible_snapshot(logic) -> Dictionary:
	var alive_cnt := 0
	var total_pool := 0.0
	var forms := []
	for i in logic.enemies.size():
		var e = logic.enemies[i]
		if not (e is XEnemy) or not e.is_alive() or e.hidden:
			continue
		alive_cnt += 1
		total_pool += maxf(0.0, float(e.hp)) + maxf(0.0, float(e.shield))
		forms.append("%d:%d" % [i, int(e.enemy_id)])
	return {"alive": alive_cnt, "pool": total_pool, "forms": forms}


## 初始化本场进度基线（存在 logic meta，不留静态引用）
static func init_battle(logic) -> void:
	if logic == null:
		return
	var snap := _visible_snapshot(logic)
	var seen := {}
	for f in snap.forms:
		seen[f] = true
	logic.set_meta("hs_progress", {
		"best_alive": int(snap.alive),
		"best_pool": float(snap.pool),
		"seen_forms": seen,
		"no_progress": 0,
		"last_checked_turn": 0,
	})


## 队伍是否仍有具备恢复拍钢资格的佩戴者：
## - 有存活出战佩戴者 → true；
## - 全阵亡但存在存活出战队友拥有结构安全的复活技能 → true（若仍无法推进将由周期无进展熔断兜底）；
## - 否则 false（当回合末即时退场）。
static func has_recoverable_wearer(logic) -> bool:
	var dead_wearers := 0
	for a in logic.actors:
		if not (a is XActor) or XHeartsteel.gear(a).is_empty():
			continue
		if a.is_alive():
			return true
		dead_wearers += 1
	if dead_wearers <= 0:
		return false
	for ally in logic.actors:
		if not (ally is XActor) or not ally.is_alive():
			continue
		for sk in logic.battle_skills(ally):
			if _is_revive_skill_shape(sk):
				return true
	return false


## 回合末评估实际击杀进度与佩戴者可恢复资格（在 end_turn 末尾、确认未分胜负时调用）
static func on_turn_end(logic) -> void:
	if not active_battle(logic) or logic.is_won() or logic.is_lost() or logic.aborted or logic.heartsteel_exit:
		return
	if not logic.has_meta("hs_progress"):
		init_battle(logic)
	if not has_recoverable_wearer(logic):
		logic.heartsteel_exit = true
		logic.heartsteel_exit_reason = EXIT_NO_WEARER
		return
	var cycle := 2 if XHeartsteel.TURN_CD_V035 else 3
	var first_turn := 2 if XHeartsteel.TURN_CD_V035 else 3
	var t := int(logic.turn)
	if t < first_turn or (t - first_turn) % cycle != 0:
		return
	var st: Dictionary = logic.get_meta("hs_progress")
	if int(st.get("last_checked_turn", 0)) == t:
		return
	st["last_checked_turn"] = t
	var snap := _visible_snapshot(logic)
	var alive_cnt := int(snap.alive)
	var pool := float(snap.pool)
	var seen: Dictionary = st.seen_forms
	var new_form := false
	for f in snap.forms:
		if not seen.has(f):
			seen[f] = true
			new_form = true
	var progressed := false
	if alive_cnt < int(st.best_alive):
		progressed = true
		st.best_alive = alive_cnt
		st.best_pool = pool
	elif alive_cnt == int(st.best_alive) and pool < float(st.best_pool) - 0.5:
		progressed = true
		st.best_pool = pool
	elif new_form:
		progressed = true
		st.best_pool = pool
	if progressed:
		st.no_progress = 0
	else:
		st.no_progress = int(st.no_progress) + 1
		if int(st.no_progress) >= NO_PROGRESS_CYCLES:
			logic.heartsteel_exit = true
			logic.heartsteel_exit_reason = EXIT_NO_PROGRESS
