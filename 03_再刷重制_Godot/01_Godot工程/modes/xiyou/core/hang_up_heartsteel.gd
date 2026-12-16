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

const SAFE_EFFECT_CODES := [11, 12, 13, 21, 22, 31, 32, 33, 34]
const UNSAFE_NOTE_MARKERS := [
	"<Custom ", "<Before Eval", "<After Eval", "Eval>",
	"queueForceAction", "forceAction", "COMMON EVENT",
	"<Setup Action", "<Whole Action", "<Target Action", "<Follow Action", "<Finish Action",
	"<StartAEPushState", "<StartPushState", "<StartWTPushState",
	"<Hide in Battle>", "<ChangeTo", "<Target Eval",
]
const UNSAFE_STATE_MARKERS := ["<Custom ", "Eval>", "queueForceAction", "forceAction", "COMMON EVENT"]
const UNSAFE_FORMULA_MARKERS := ["enemies", "troop", "forceAction", "addState", "gainHp", "setHp"]


static func cycle_turns() -> int:
	return 2 if XHeartsteel.TURN_CD_V035 else 3


## 本场战斗是否处于叠钢模式快照
static func active_battle(logic) -> bool:
	return logic != null and bool(logic.heartsteel_hangup)


## 本场挂机会话是否已主动停挂或被新会话替代（防战中停后重开把旧场重新绑到新会话）
static func session_stopped(logic) -> bool:
	if not active_battle(logic):
		return false
	if bool(logic.heartsteel_stop_requested):
		return true
	var s: XState = logic.state
	if s == null or not XHangUp.is_active(s):
		return true
	if int(logic.heartsteel_session_id) > 0 and XHangUp.active_session_id(s) != int(logic.heartsteel_session_id):
		return true
	return false


## 轮询并锁死战中主动停挂状态（一旦检测到原会话结束，本场不可逆转地标记停挂退场）
static func poll_session_stop(logic) -> bool:
	if not session_stopped(logic):
		return false
	logic.heartsteel_stop_requested = true
	logic.heartsteel_exit = true
	return true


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

## 严格校验技能本体、效果（禁 44 公共事件及非常规效果）、行动序列、备注脚本、附加状态与公式，
## 确保绝不通过公共事件（如 5781 蔷薇领域、8152 逐浪、5567 黄庭甘露）、行动序列（如 1016 我的忏悔）
## 或自定义状态脚本产生任何对敌派生伤害／强制行动。
static func _skill_struct_safe(sk: Dictionary) -> bool:
	if sk.is_empty() or XBattleLogic.is_item(sk):
		return false
	var sid := int(sk.get("id", 0))
	if sid <= XBattleLogic.GUARD_SKILL or sid == LOTUS_SKILL_ID:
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
	if dtype == 3:
		var formula := str(sk.get("damage", {}).get("formula", ""))
		for fm in UNSAFE_FORMULA_MARKERS:
			if formula.findn(fm) >= 0:
				return false
	for ef in sk.get("effects", []):
		var code := int(ef.get("code", 0))
		if not SAFE_EFFECT_CODES.has(code):
			return false
		if code == 21:
			var st := XDB.rec("States", int(ef.get("dataId", 0)))
			var snote := str(st.get("note", ""))
			for sm in UNSAFE_STATE_MARKERS:
				if snote.findn(sm) >= 0:
					return false
	return true


static func _skill_base_safe(logic, a: XActor, sk: Dictionary) -> bool:
	return _skill_struct_safe(sk) and logic.can_use(a, sk)


static func _is_revive_skill_shape(sk: Dictionary) -> bool:
	if not _skill_struct_safe(sk):
		return false
	var scope := int(sk.get("scope", 0))
	if not scope in [9, 10]:
		return false
	var dtype := int(sk.get("damage", {}).get("type", 0))
	if dtype == 3:
		return true
	for ef in sk.get("effects", []):
		if int(ef.get("code", 0)) == 22 and int(ef.get("dataId", 0)) == 1:
			return true
	return false


static func _has_real_heal_effect(sk: Dictionary) -> bool:
	for ef in sk.get("effects", []):
		if int(ef.get("code", 0)) == 11 and (float(ef.get("value1", 0.0)) > 0.0 or float(ef.get("value2", 0.0)) > 0.0):
			return true
	if int(sk.get("damage", {}).get("type", 0)) == 3:
		var f := str(sk.get("damage", {}).get("formula", "")).strip_edges()
		if f != "" and f != "0" and not f.ends_with("; 0") and not f.ends_with(";0"):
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
	var units := {}
	for i in logic.enemies.size():
		var e = logic.enemies[i]
		if not (e is XEnemy) or not e.is_alive() or e.hidden:
			continue
		alive_cnt += 1
		total_pool += maxf(0.0, float(e.hp)) + maxf(0.0, float(e.shield))
		units[i] = int(e.enemy_id)
	return {"alive": alive_cnt, "pool": total_pool, "units": units}


## 初始化本场进度基线（存在 logic meta，不留静态引用）与挂机会话令牌
static func init_battle(logic) -> void:
	if logic == null:
		return
	logic.heartsteel_session_id = XHangUp.active_session_id(logic.state)
	logic.heartsteel_stop_requested = false
	var snap := _visible_snapshot(logic)
	var seen := {}
	for slot in snap.units:
		seen["%d:%d" % [int(slot), int(snap.units[slot])]] = true
	logic.set_meta("hs_progress", {
		"best_alive": int(snap.alive),
		"best_pool_by_alive": {int(snap.alive): float(snap.pool)},
		"prev_visible": (snap.units as Dictionary).duplicate(),
		"seen_forms": seen,
		"no_progress": 0,
		"last_checked_turn": 0,
	})


## 某限制性状态或封印状态是否带有明确自动解除回合（短暂受限）
static func _is_temp_state(a: XActor, stid: int) -> bool:
	var st := XDB.rec("States", stid)
	if st.is_empty():
		return false
	return int(st.get("autoRemovalTiming", 0)) > 0 and int(a.state_turns.get(stid, 0)) > 0


## 角色当前是否处于永久不可行动或永久混乱（存在无自动解除回合的 restriction >= 1 状态）
static func _has_permanent_control(a: XActor) -> bool:
	for stid in a.state_ids:
		var st := XDB.rec("States", int(stid))
		if int(st.get("restriction", 0)) >= 1 and not _is_temp_state(a, int(stid)):
			return true
	return false


## 校验角色在移除短暂冷却／短暂沉默／短暂资源缺口（有明确自然回蓝／回 TP）后，
## 是否真正满足同一安全规则下的 can_use（无副作用、完整还原原值）。
static func _revive_temporarily_recoverable(logic, ally: XActor, sk: Dictionary) -> bool:
	if _has_permanent_control(ally):
		return false
	if logic.can_use(ally, sk):
		return true
	var max_wait := NO_PROGRESS_CYCLES * cycle_turns()
	var sid := int(sk.get("id", 0))
	var stype := int(sk.get("stypeId", 0))
	# 1. 冷却／预热必须在有限观察窗口内可转好
	var cd_left := ally.cooldown_left(sid)
	var wu_left := ceili(float(ally.warmups.get(sid, 0)))
	if cd_left > max_wait or wu_left > max_wait:
		return false
	# 2. HP 消耗不够不视作短暂恢复
	if not logic.can_pay_hp(ally, sk):
		return false
	# 3. MP／TP 缺口必须有明确自然回复（mrg／trg > 0 且窗口内可攒够），否则灰色复活技立刻判不可恢复
	var cost: Dictionary = logic.skill_cost(ally, sk)
	var need_mp := int(cost.get("mp", 0))
	var need_tp := int(cost.get("tp", 0))
	var glutton = XAlienBattle.glutton_mp(ally)
	var cur_mp := float(ally.mp) if glutton == null else float(glutton)
	if cur_mp < float(need_mp):
		var mp_per_turn := floorf(ally.mmp * ally.mrg)
		if glutton != null or ally.mrg <= 0.0 or cur_mp + mp_per_turn * float(max_wait) < float(need_mp):
			return false
	if ally.tp < float(need_tp):
		var tp_per_turn := floorf(ally.max_tp() * ally.trg)
		if ally.trg <= 0.0 or ally.tp + tp_per_turn * float(max_wait) < float(need_tp):
			return false
	# 4. 若存在技能或类型封印，收集来自临时状态（autoRemovalTiming > 0）的封印状态
	var temp_seal_ids := []
	for stid in ally.state_ids:
		var st := XDB.rec("States", int(stid))
		var seals_this := false
		for tr in st.get("traits", []):
			var code := int(tr.get("code", 0))
			var did := int(tr.get("dataId", 0))
			if (code == XBattler.TRAIT_SKILL_SEAL and did == sid) or (code == XBattler.TRAIT_STYPE_SEAL and stype > 0 and did == stype):
				seals_this = true
				break
		if seals_this:
			if not _is_temp_state(ally, int(stid)):
				return false
			temp_seal_ids.append(int(stid))
	# 5. 临时放宽上述已核验的短暂限制后复查完整 can_use（覆盖物品、武器、永久封印、专属条件等），随后原样恢复
	var had_cd := ally.cooldowns.has(sid)
	var old_cd = ally.cooldowns.get(sid, 0)
	var had_wu := ally.warmups.has(sid)
	var old_wu = ally.warmups.get(sid, 0)
	var old_mp := ally.mp
	var old_tp := ally.tp
	var old_states := ally.state_ids.duplicate()
	if had_cd:
		ally.cooldowns[sid] = 0
	if had_wu:
		ally.warmups[sid] = 0
	if ally.mp < float(need_mp):
		ally.mp = float(need_mp)
	if ally.tp < float(need_tp):
		ally.tp = float(need_tp)
	if not temp_seal_ids.is_empty():
		var filtered := []
		for stid in ally.state_ids:
			if not temp_seal_ids.has(int(stid)):
				filtered.append(stid)
		ally.state_ids.assign(filtered)
	var ok: bool = bool(logic.can_use(ally, sk))
	# 完整还原
	if had_cd:
		ally.cooldowns[sid] = old_cd
	if had_wu:
		ally.warmups[sid] = old_wu
	ally.mp = old_mp
	ally.tp = old_tp
	if not temp_seal_ids.is_empty():
		ally.state_ids.assign(old_states)
	return ok


## 队伍是否仍有具备恢复拍钢资格的佩戴者（复用同一套安全复活＋目标校验规则）：
## - 有存活出战佩戴者 → true；
## - 全阵亡但存在存活队友现在可安全复活，或仅因短暂控制／短暂冷却／短暂沉默／有明确自然回复的短缺而暂不可用 → true；
## - 否则（如仅有缺蓝且无回蓝的灰色复活技、永久失能、无安全复活技或目标校验不通过）→ false（当回合末即时退场）。
static func has_recoverable_wearer(logic) -> bool:
	var dead_wearers := []
	for a in logic.actors:
		if not (a is XActor) or XHeartsteel.gear(a).is_empty():
			continue
		if a.is_alive():
			return true
		dead_wearers.append(a)
	if dead_wearers.is_empty():
		return false
	for ally in logic.actors:
		if not (ally is XActor) or not ally.is_alive():
			continue
		var can_act_now: bool = bool(logic.can_move(ally)) and not XConfusion.confused(ally)
		for sk in logic.battle_skills(ally):
			if not _is_revive_skill_shape(sk):
				continue
			var hits_dead := false
			for dw in dead_wearers:
				if _targets_safe_for_ally(logic, ally, sk, dw):
					hits_dead = true
					break
			if not hits_dead:
				continue
			if can_act_now and logic.can_use(ally, sk):
				return true
			if _revive_temporarily_recoverable(logic, ally, sk):
				return true
	return false


## T811（挂机叠钢卡顿，O-待定）：叠钢一场不限回合，战斗规则随机流的抽取日志 rule.journal 每次抽数记一条、整场不清，
## 每回合约一百条、内存约 90 KB（量数见 04_验证/T811_叠钢卡顿），挂几千回合会多占几百 MB。这份日志只给回放导出和测试看，
## 不参与抽数（抽到第几个看 draws 和随机数发生器本身）；回合末清空，随机数顺序、叠层与结算都不变。
## 回退：TRIM_RULE_JOURNAL = false（整场照旧累积）。
static var TRIM_RULE_JOURNAL := true

## 回合末评估实际击杀进度与佩戴者可恢复资格（在正式回合末敌群事件 troop_events(null, true) 完成后调用）
static func on_turn_end(logic) -> void:
	if not active_battle(logic):
		return
	if TRIM_RULE_JOURNAL and logic.random != null and logic.random.rule != null:
		logic.random.rule.journal.clear()
	if logic.is_won() or logic.is_lost() or logic.aborted or logic.heartsteel_exit:
		return
	if not logic.has_meta("hs_progress"):
		init_battle(logic)
	if not has_recoverable_wearer(logic):
		logic.heartsteel_exit = true
		logic.heartsteel_exit_reason = EXIT_NO_WEARER
		return
	var cycle := cycle_turns()
	var first_turn := cycle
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
	var prev_vis: Dictionary = st.get("prev_visible", {})
	var seen: Dictionary = st.seen_forms
	var new_transform := false
	for slot in snap.units:
		var eid := int(snap.units[slot])
		var key := "%d:%d" % [int(slot), eid]
		# 严格区分既有活敌首次变身（原槽位上周期已在场存活且 enemy_id 变更）与新出现的召唤／复活／出场单位
		if prev_vis.has(slot) and int(prev_vis[slot]) != eid and not seen.has(key):
			new_transform = true
		seen[key] = true
	st["prev_visible"] = (snap.units as Dictionary).duplicate()
	var pools: Dictionary = st.get("best_pool_by_alive", {})
	var progressed := false
	if alive_cnt < int(st.best_alive):
		progressed = true
		st.best_alive = alive_cnt
		pools[alive_cnt] = minf(float(pools.get(alive_cnt, pool)), pool)
	elif new_transform:
		progressed = true
		pools[alive_cnt] = pool
	elif pools.has(alive_cnt):
		if pool < float(pools[alive_cnt]) - 0.5:
			progressed = true
			pools[alive_cnt] = pool
	else:
		# 活敌数高于历史已记录档位（如新增召唤）：静默记录该档基线，不视为进展、不重置无进展计数
		pools[alive_cnt] = pool
	st["best_pool_by_alive"] = pools
	if progressed:
		st.no_progress = 0
	else:
		st.no_progress = int(st.no_progress) + 1
		if int(st.no_progress) >= NO_PROGRESS_CYCLES:
			logic.heartsteel_exit = true
			logic.heartsteel_exit_reason = EXIT_NO_PROGRESS
