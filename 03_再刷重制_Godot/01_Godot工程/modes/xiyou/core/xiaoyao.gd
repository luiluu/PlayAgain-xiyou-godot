class_name XXiaoyao
extends RefCounted
## 【小A·T766】165 李逍遥多段攻击卡顿修复（Kyo 12-09「李逍遥的攻击段数太多了也卡」；照 T730 奈叶 D319 思路）：
##
## 问题成因：
## 1. 西游档李逍遥专武 78 戮仙剑／92 天外天·轩辕剑带 <Replace Attack: 9926>，使全体十段「万剑归宗」（whole 1＋target 10＝11 段）
##    成为普攻（is_attack=true），叠加自带 9930 人剑合一（State 2564，攻击次数 +3）与道法连击／装备／状态后，
##    times 可达 4～20+，8 敌单次出招 352～1760 段（一回合再动 2～3 次可达数千段）。
## 2. XActionSequence 的 target 段按 all_targets（8×times＝32～160 项）逐项重播 Animation 1035＋156 帧 wait＋10 次 action effect
##    （每次再塞 7 帧日志方法），导致仅裸装带戮仙剑（times=4）单次出招演出长达 5075 帧（84.6 秒），4 倍速仍需 54.7 秒；
##    纯逻辑结算 352～1760 次完整 _invoke（每次 4.74ms，其中 _damage_value 占 3.08ms）耗时 1.83～8.12 秒，whole 首帧拉取掉帧 172～900ms。
## 3. 天启篇另查出 actor.gd replace_attack_objects 未过 XTianqiSkills.gear_view，导致专武 <Replace Attack: 10753> 未生效、错把 10 段 9926 当普攻，
##    且 10753／9926 保留了 156 帧 target wait 导致演出 14.5～41.1 秒。
##
## 四开关均独立可回退（全部置 false＝100% 回到修前逐项演出、逐段结算、拍快照、全弹字）：
## - BATCH_HITS（照 T730 A3）：西游档李逍遥 9926 守卫全过时，同一目标连续 N 段合批结算（每敌仅跑 1～2 次模块派发、按 (roll, crit) 查表，
##   严格按原顺序消费随机流、逐段浮点模拟减血与 record_hp／受伤充 TP，最后合并 1 次 gain）。实际伤害与击杀判定按位一致。
## - LIGHT_EXTRA（照 T730 A1）：西游档李逍遥 9926 合批与退回逐段兜底期间免拍 XResourceContext before／after 快照、免冗余 effectJournal 深拷贝、
##   同目标连续逐段仅末段拍 views。
## - POPUP_CAP（照 T730 B1，D319）：西游档李逍遥 9926 单次行动每个目标最多显示 96 个 HP 伤害数字（与轮回困难 1460/1461 等后置附伤共用额度），
##   超出的段数伤害、击杀、伤害统计、连击数照常结算、不再追加弹字。
## - COMPACT_SEQ：李逍遥全体剑招（西游档 9926、天启篇 9926／10753）合并 target 阶段按 all_targets 重复播出的动画／156 帧等待／空日志等待，
##   改为 1 轮全体剑雨演出，结算顺序、目标顺序、随机数顺序与伤害击杀判定零改动。

const ACTOR := 165
const SKILL_WANJIAN := 9926
const SKILL_WANJIAN_3 := 10753
const POPUP_MAX := 96  # 对齐 T730 XNanoha.ACS_VISIBLE（D319）
const COMPACT_WAIT := "15"
const WANJIAN_ANIM := "ANIMATION 1035"
const WANJIAN_FORMULA := "(60000+a.atk*170+a.agi*250)*(a.level*0.025)*(1+user.skillMasteryLevel(item.id))*(Math.floor(Math.random()*10))*(1+a.tp*0.001)"

static var BATCH_HITS := true
static var LIGHT_EXTRA := true
static var POPUP_CAP := true
static var COMPACT_SEQ := true

## 单次测试／探针可核对统计：最近一次行动走合批的段数与合批次数
static var last_batched_hits := 0
static var last_batch_calls := 0


static func is_wanjian(u, skill: Dictionary) -> bool:
	if not (u is XActor) or int(u.actor_id) != ACTOR:
		return false
	if XBattleLogic.is_item(skill) or skill.has("_alienMode"):
		return false
	var sid := int(skill.get("id", 0))
	return sid == SKILL_WANJIAN or sid == SKILL_WANJIAN_3


static func _is_xiyou(logic) -> bool:
	return logic != null and logic.state != null and not XTianqi.active(logic.state)


static func compact_active(logic, u, skill: Dictionary) -> bool:
	return COMPACT_SEQ and is_wanjian(u, skill) and logic != null


static func begin_action(logic, u, skill: Dictionary) -> void:
	if logic == null:
		return
	if is_wanjian(u, skill):
		last_batched_hits = 0
		last_batch_calls = 0
		logic.set_meta("_xiaoyao_act", {
			"xiyou": _is_xiyou(logic),
			"skill_id": int(skill.get("id", 0)),
			"popups": {},  # target instance_id -> 已分配 HP 弹字数
			"light_fallback": false,
			"dmg_cache": {},  # target instance_id -> {"sig": Array, "reports": Dictionary, "vals": Dictionary}
		})
	elif logic.has_meta("_xiaoyao_act"):
		logic.remove_meta("_xiaoyao_act")


static func end_action(logic) -> void:
	if logic != null and logic.has_meta("_xiaoyao_act"):
		logic.remove_meta("_xiaoyao_act")


## battle_logic._apply_core 查询：当前是否处于西游档李逍遥 9926 退回逐段免快照兜底期
static func is_light_fallback(logic) -> bool:
	if not LIGHT_EXTRA or logic == null or not logic.has_meta("_xiaoyao_act"):
		return false
	var st: Dictionary = logic.get_meta("_xiaoyao_act")
	return bool(st.get("xiyou", false)) and bool(st.get("light_fallback", false))


static func _popup_cap_on(logic) -> bool:
	if not POPUP_CAP or logic == null or not logic.has_meta("_xiaoyao_act"):
		return false
	var st: Dictionary = logic.get_meta("_xiaoyao_act")
	return bool(st.get("xiyou", false)) and int(st.get("skill_id", 0)) == SKILL_WANJIAN


## 为目标 t 申请最多 want 个 HP 弹字额度；西游档且 POPUP_CAP 开时受整次行动每目标 96 上限约束
static func _take_popup_budget(logic, t: XBattler, want: int) -> int:
	if want <= 0:
		return 0
	if not _popup_cap_on(logic):
		return want
	var st: Dictionary = logic.get_meta("_xiaoyao_act")
	var book: Dictionary = st.popups
	var key := t.get_instance_id()
	var used := int(book.get(key, 0))
	var allow := mini(want, maxi(0, POPUP_MAX - used))
	book[key] = used + allow
	return allow


## 给 XActionSequence._action_effect 在 COMPACT_SEQ=false 时仍可独立生效 POPUP_CAP
static func cap_hits(logic, entries: Array) -> void:
	if not _popup_cap_on(logic):
		return
	for x in entries:
		if x is Dictionary and str(x.get("type", "")) == "hit":
			_apply_popup_cap_to_hit(logic, x.target, x)


## 退回逐段时对单条 hit 记录套用整次行动每目标 96 弹字上限（与轮回困难 1460/1461 等 r.extra 共用额度）
static func _apply_popup_cap_to_hit(logic, t: XBattler, r: Dictionary) -> void:
	if not _popup_cap_on(logic) or not (r is Dictionary) or str(r.get("type", "")) != "hit":
		return
	if bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return
	var extras: Array = r.get("extra", [])
	if not extras.is_empty():
		var allow_ex := _take_popup_budget(logic, t, extras.size())
		if allow_ex < extras.size():
			r.extra = extras.slice(0, allow_ex)
	var shown: Dictionary = r.get("shown", {"hp": r.get("hp", 0.0)})
	var pq: Array = r.get("popupQueue", [])
	var has_main := not bool(r.get("element_immune", false)) and (
		float(shown.get("hp", 0.0)) != 0.0
		or r.has("popup_hp")
		or pq.any(func(row): return bool(row.get("hpAffected", false)))
	)
	if has_main:
		if _take_popup_budget(logic, t, 1) <= 0:
			r["suppress_main_popup"] = true


## 把 all_targets 按连续相同目标分块：[[t, count], ...]（保持原顺序与重复次数完全一致）
static func _group_runs(list: Array) -> Array:
	var runs := []
	for t in list:
		if t == null:
			continue
		if not runs.is_empty() and is_same(runs[-1][0], t):
			runs[-1][1] = int(runs[-1][1]) + 1
		else:
			runs.append([t, 1])
	return runs


## 检查 target 序列是否纯由万剑归宗这类简单演出＋无参 action effect 构成，返回单遍 action effect 数；若含条件／改状态等则返回 -1 走原路径
static func _target_eff_count(list: Array) -> int:
	var eff := 0
	for entry in list:
		var nm := str(entry[0]).to_upper()
		var args: Array = entry[1] if entry.size() > 1 else []
		if nm == "ACTION EFFECT":
			if not args.is_empty() and str(args[0]) != "":
				return -1
			eff += 1
		elif nm == "WAIT" or nm == "END" or nm.begins_with("MOTION ") or nm.begins_with("ANIMATION "):
			continue
		else:
			return -1
	return eff


## 接管 XActionSequence 的 whole／target 阶段（返回 true 表示已处理；false 退回原逻辑）
static func run_compact_phase(seq: XActionSequence, phase: String, list: Array) -> bool:
	var logic := seq.logic
	var u := seq.user
	var skill := seq.skill
	if seq.all_targets.is_empty():
		return false
	if phase == "whole":
		seq._list = list
		for li in list.size():
			var entry = list[li]
			seq._line = li
			var name := str(entry[0])
			var args: Array = entry[1] if entry.size() > 1 else []
			if not seq._conditions_met(name):
				continue
			var upper := name.to_upper()
			if upper.begins_with("IF "):
				return false
			if not seq._seq_open:
				seq._open_seq_resume(seq._phase, seq._phase_entered)
			if upper == "ACTION EFFECT" and (args.is_empty() or str(args[0]) == ""):
				_emit_chunked_effects(seq, _group_runs(seq.all_targets), 1)
				if seq._break:
					return true
				continue
			if seq.stream != null and upper == "ACTION EFFECT":
				seq.stream.gate()
			var mark := seq._visual_entry(upper, args)
			seq.logs.append(mark)
			if upper == "PERFORM FINISH":
				seq._performed_finish = true
			seq._gains = []
			seq._command(upper, args)
			seq._sync_state_reserves()
			if not seq._gains.is_empty():
				mark.gains = seq._gains
			if XActionSequence.STATE_CMD.search(mark.name):
				mark.views = logic.views()
			mark.broke = seq._break
			mark.user_dead = u.is_dead()
			if seq._break:
				return true
			if seq._pending_ce and seq._yields_checkpoint(upper, args):
				seq._checkpoint()
				if logic.aborted or logic.game_over or (logic.is_over() and u.is_dead()):
					seq._break = true
					return true
		return true
	if phase == "target":
		var eff_per_pass := _target_eff_count(list)
		if eff_per_pass <= 0:
			return false
		var runs := _group_runs(seq.all_targets)
		if runs.is_empty():
			return false
		# 1 轮全体剑雨演出：chant + 全体一次 Animation 1035 + 简短 wait + 分片停点结算全部目标的 target 段
		var unique_targets := []
		for run in runs:
			if not unique_targets.has(run[0]):
				unique_targets.append(run[0])
		seq.targets = unique_targets
		var anim_cmd := WANJIAN_ANIM
		for entry in list:
			var up := str(entry[0]).to_upper()
			if up.begins_with("ANIMATION "):
				anim_cmd = up
				break
		if not seq._seq_open:
			seq._open_seq_resume(seq._phase, seq._phase_entered)
		seq.logs.append(seq._visual_entry("MOTION CHANT", ["user"]))
		seq.logs.append(seq._visual_entry(anim_cmd, ["targets"]))
		seq.logs.append(seq._visual_entry("WAIT", [COMPACT_WAIT]))
		_emit_chunked_effects(seq, runs, eff_per_pass)
		return true
	return false


## 将一次全体多段结算按原目标顺序切成若干小停点（西游档每 4 敌一停点、天启篇每 3 段一停点），停点间夹 WAIT 1 摊平单帧耗时
static func _emit_chunked_effects(seq: XActionSequence, runs: Array, mult: int) -> void:
	var logic := seq.logic
	var u := seq.user
	if not _is_xiyou(logic):
		var first_chunk := true
		for run in runs:
			var left := int(run[1]) * mult
			while left > 0:
				var take := mini(3, left)
				left -= take
				if not first_chunk:
					seq.logs.append(seq._visual_entry("WAIT", ["1"]))
				first_chunk = false
				if seq.stream != null:
					seq.stream.gate()
				var eff_mark := seq._visual_entry("ACTION EFFECT", [])
				seq.logs.append(eff_mark)
				_run_grouped_effects(seq, [[run[0], take]], 1, left > 0)
				seq._sync_state_reserves()
				eff_mark.broke = seq._break
				eff_mark.user_dead = u.is_dead()
				if seq._break:
					return
		return
	var idx := 0
	while idx < runs.size():
		var slice_runs := runs.slice(idx, mini(idx + 4, runs.size()))
		if idx > 0:
			seq.logs.append(seq._visual_entry("WAIT", ["1"]))
		if seq.stream != null:
			seq.stream.gate()
		var eff_mark := seq._visual_entry("ACTION EFFECT", [])
		seq.logs.append(eff_mark)
		_run_grouped_effects(seq, slice_runs, mult)
		seq._sync_state_reserves()
		eff_mark.broke = seq._break
		eff_mark.user_dead = u.is_dead()
		if seq._break:
			return
		idx += 4


static func _run_grouped_effects(seq: XActionSequence, runs: Array, mult: int, force_compact_last := false) -> void:
	var logic := seq.logic
	var u := seq.user
	var skill := seq.skill
	seq._last_hit = false
	var tq_active := not _is_xiyou(logic)
	for run in runs:
		var t0: XBattler = run[0]
		var total_hits := int(run[1]) * mult
		if total_hits <= 0 or t0 == null:
			continue
		if not tq_active and BATCH_HITS and total_hits >= 2 and _can_batch(logic, u, skill, t0):
			var res := _resolve_batched(logic, u, skill, t0, total_hits)
			for x in res:
				if x is Dictionary and x.get("type") == "hit" and is_same(x.get("user"), u) and not bool(x.get("missed", false)) and not bool(x.get("evaded", false)):
					seq._last_hit = true
			seq.logs.append_array(res)
			continue
		# 退回逐段（天启篇、单段、或守卫不满足时的护盾／异化／轮回附伤／复活等）：
		# 照原 _action_effect 逐段调用 logic._invoke，并套用 LIGHT_EXTRA 免快照、同目标只末段拍 views、compact_hit 与 96 弹字上限
		var st_meta: Dictionary = logic.get_meta("_xiaoyao_act") if logic.has_meta("_xiaoyao_act") else {}
		var prev_light := bool(st_meta.get("light_fallback", false))
		if not tq_active and LIGHT_EXTRA and not st_meta.is_empty():
			st_meta["light_fallback"] = true
		var group_hits := []
		for _i in total_hits:
			var t = XTianqiWeakAffix.segment_target(logic, u, skill, t0) if tq_active else t0
			if t == null:
				continue
			if not [9, 10].has(int(skill.get("scope", 0))):
				if tq_active:
					var rt = XTianqiQiyinEffects.seq_redirect(logic, u, skill, t)
					if rt != null:
						t = rt
				if t.is_dead():
					continue
			var got: Array = logic._invoke(u, skill, t)
			for x in got:
				if x is Dictionary and x.get("type") == "hit":
					_apply_popup_cap_to_hit(logic, x.target, x)
					if is_same(x.get("user"), u) and not bool(x.get("missed", false)) and not bool(x.get("evaded", false)):
						seq._last_hit = true
			group_hits.append_array(got)
		if not st_meta.is_empty():
			st_meta["light_fallback"] = prev_light
		# 紧凑逐段：中间 hit 标 compact_hit 跳过 7 帧空日志等待，西游档 LIGHT_EXTRA 时只给每目标最后一条 hit 拍 views（中间段免 0.64ms×N）
		var last_hit_idx := {}
		for idx in group_hits.size():
			var x = group_hits[idx]
			if x is Dictionary and x.get("type") == "hit":
				last_hit_idx[(x.target as Object).get_instance_id()] = idx
		for idx in group_hits.size():
			var x = group_hits[idx]
			if x is Dictionary and x.get("type") == "hit":
				var is_last := (not force_compact_last) and int(last_hit_idx.get((x.target as Object).get_instance_id(), -1)) == idx
				if not is_last:
					x["compact_hit"] = true
					if tq_active or not LIGHT_EXTRA:
						var vl := [x.target]
						if x.get("user") is XBattler:
							vl.append(x.user)
						x.views = logic.views(vl)
				else:
					var vl := [x.target]
					if x.get("user") is XBattler:
						vl.append(x.user)
					x.views = logic.views(vl)
		seq.logs.append_array(group_hits)


## ---- 西游档 9926 万剑归宗精确合批（守卫全过才进，任一条不过自动退回逐段） ----
static func _can_batch(logic: XBattleLogic, u: XBattler, skill: Dictionary, t: XBattler) -> bool:
	if not BATCH_HITS or not _is_xiyou(logic):
		return false
	if not (u is XActor) or int(u.actor_id) != ACTOR or int(skill.get("id", 0)) != SKILL_WANJIAN:
		return false
	if XBattleLogic.is_item(skill) or skill.has("_alienMode") or XImportedBalance.blocks(u, skill):
		return false
	var dmg: Dictionary = skill.get("damage", {})
	if int(dmg.get("type", 0)) != 1 or int(dmg.get("variance", 0)) != 0:
		return false
	if str(dmg.get("formula", "")) != WANJIAN_FORMULA:
		return false
	if int(skill.get("tpGain", 0)) != 0 or XDamage.item_mode(skill) == "mixed":
		return false
	if not (t is XEnemy) or not t.is_alive() or t.hidden:
		return false
	if t.hp > t.mhp or t.shield > 0.0 or not XShieldLedger._list(t).is_empty():
		return false
	if not XResourceContext.supported(t).is_empty():
		return false
	# 反射、反击、掩护、命中、闪避
	var sure := logic.certain_hit(u, skill)
	var mrf := 0.0 if sure else (t.mrf if XDamage.is_magical(skill) else 0.0) + XDamage.element_reflect_rate(skill, u, t)
	if mrf > 0.0:
		return false
	var cnt := t.cnt if XDamage.is_physical(skill) and t.is_alive() and not logic._restricted(t) and not sure and not XGarou.no_counter(t) else 0.0
	if cnt > 0.0:
		return false
	if not is_same(logic.substitute_for(skill, t), t):
		return false
	if logic.item_hit(u, skill, t) < 1.0 or logic.item_eva(u, skill, t) > 0.0:
		return false
	# 攻方无普通攻击附加状态、无被动挂状态、无吸血、无金剪
	if not u.attack_states().is_empty():
		return false
	var pc: Dictionary = u.passive_cache()
	if not (pc.get("pushStates", []) as Array).is_empty() or not (pc.get("pushSelfStates", []) as Array).is_empty():
		return false
	if XLifeSteal.amount(u, skill, 100.0) > 0.0:
		return false
	if XStateEffects.FIX_SCISSORS_CRIT_1068 and u.is_state_affected(1068):
		return false
	# 目标无受伤解除状态
	for st in t.states():
		if bool(st.get("removeByDamage", false)):
			return false
	# 攻防双方无会产生副作用的状态脚本（允许攻方纯算术 confirm，如 2563 强大的守夜人）
	if not _states_pure_for_attacker(u) or not _states_pure_for_defender(t):
		return false
	# 异化／漩涡异化／谷雨／黑闪／绑定／心钢／云裳／屠苏／璇／真火／魔导模块干扰守卫
	if XGuyu.would_isolate() or not is_same(XGuyu.owner(u), u):
		return false
	var enemy := t as XEnemy
	if not enemy.alien.is_empty() or t.has_meta("xalien_life") or t.has_meta("xalien_protector") \
			or XAlienBattle.frame_blocks_hp(t) or XAlienBattle.blocks_damage(u, t) \
			or XAlienBattle.erosion_shield(logic, u, t, 1.0, skill):
		return false
	if XRiftAlien.active(logic):
		return false
	if XBinding.blocks_apply(u, t) or XBinding.blocks_hp_loss(t):
		return false
	if XBlackFlash.boosted(t) or XBlackFlash.valid(u):
		return false
	if XHeartsteel.blocks_apply(u, skill):
		return false
	if XTusu.tusu() != null or XYunshang._cloud(logic) != null:
		return false
	if XState.current != null and XState.current.battle_members().any(func(m): return XXuanBattle.is_xuan(m) or (m is XActor and int(m.actor_id) == 36)):
		return false
	if not XBattleLogic.after_eval_force_of(skill).is_empty():
		return false
	return true


static func _states_pure_for_attacker(u: XBattler) -> bool:
	for st in u.states():
		for e in st.get("effects", []):
			var ph := str(e.get("phase", ""))
			if ph in ["initiate", "respond", "establish", "conclude"]:
				return false
			if ph == "confirm":
				var op := str(e.get("op", ""))
				if not op in ["value_mul", "value_steps"]:
					return false
	return true


static func _states_pure_for_defender(t: XBattler) -> bool:
	for st in t.states():
		for e in st.get("effects", []):
			var ph := str(e.get("phase", ""))
			if ph in ["select", "react", "respond", "establish", "deselect"]:
				return false
	return true


## 预计算某一 (roll ∈ 0..9, crit ∈ {false, true}) 在当前 (u, 9926, t) 下的精确落地伤害（含 XDamage.calculate + finish + boss_output + imported + zhenqi）
static func _compute_hit_value(logic: XBattleLogic, u: XActor, skill: Dictionary, t: XEnemy, roll: int, crit: bool,
		part1: float, tp_factor: float, base_reports: Dictionary, val_cache: Dictionary, boss_ctx: XBossOutputContext) -> float:
	var key := roll * 2 + (1 if crit else 0)
	if val_cache.has(key):
		return float(val_cache[key])
	var raw := (part1 * float(roll)) * tp_factor
	var opts := {
		"critical": crit,
		"preview": false,
		"variance": false,
		"vars": logic.vars(),
		"rawValue": raw,
		"battleRound": maxi(1, logic.turn),
		"raceAction": true,
		"tianqi_logic": logic,
	}
	if base_reports.has(crit):
		opts["_batch_report"] = base_reports[crit]
	else:
		opts["_capture_report"] = true
	var calc := XDamage.calculate(skill, u, t, opts)
	if not bool(calc.get("available", true)) or is_nan(float(calc.get("value", NAN))):
		val_cache[key] = NAN
		return NAN
	if calc.has("_batch_report"):
		base_reports[crit] = calc._batch_report
	var ctx := logic._state_context(u, skill, t, {"critical": crit})
	var v: float = XDamage.finish(calc, skill, u, t, true, ctx)
	if v < 0.0 or not is_finite(v):
		val_cache[key] = NAN
		return NAN
	# 与 _execute_hp_damage_ledger + _execute_hp_damage 顺序完全一致：
	v = XAlienBattle.outgoing(logic, u, skill, v)
	if not boss_ctx.is_settled(t, "hp"):
		v = logic._boss_output_value(u, t, v)
	if v > 0.0 and XImportedBalance.scales(u, t, false):
		v = XImportedBalance.reduced(v, u)
	if logic.troop_id > 0:
		v = XZhenqi.hp_damage(t, v)
	if v < 0.0 or not is_finite(v):
		val_cache[key] = NAN
		return NAN
	val_cache[key] = v
	return v


## 对单个敌人 t 连续结算 total_hits 段 9926 万剑归宗（若未挂 IMMORTAL 且会打死，则先合批打不死的前缀，致命段退回逐段）
static func _resolve_batched(logic: XBattleLogic, u: XActor, skill: Dictionary, t: XEnemy, total_hits: int) -> Array:
	var prev_res := logic._action_resources
	var ctx := logic._new_lifecycle_resources()
	if prev_res != null:
		ctx.boss_output = prev_res.boss_output
	ctx.boss_output.enter_action(u, t)
	ctx.labels = {u: "a", t: "b"}
	logic._action_resources = ctx
	var part1 := (60000.0 + u.atk * 170.0 + u.agi * 250.0) * (float(u.level) * 0.025) * (1.0 + float(u.skillMasteryLevel(SKILL_WANJIAN)))
	var tp_factor := 1.0 + u.tp * 0.001
	var cri_rate := logic.item_cri(u, skill, t)
	var base_reports := {}
	var val_cache := {}
	var act_meta: Dictionary = logic.get_meta("_xiaoyao_act") if logic.has_meta("_xiaoyao_act") else {}
	var tid := t.get_instance_id()
	var cache_sig := [part1, tp_factor, u.state_ids.duplicate(), t.state_ids.duplicate(), t.buffs.duplicate(), u.buffs.duplicate()]
	if act_meta.has("dmg_cache"):
		var prev_c = (act_meta.dmg_cache as Dictionary).get(tid)
		if prev_c is Dictionary and prev_c.get("sig") == cache_sig:
			base_reports = prev_c.reports
			val_cache = prev_c.vals
		else:
			(act_meta.dmg_cache as Dictionary)[tid] = {"sig": cache_sig, "reports": base_reports, "vals": val_cache}
	# 若目标未挂 IMMORTAL，先算最大单段伤害（roll=9），确保合批段绝对不致死；致死边界后退回逐段 _invoke
	var safe_count := total_hits
	if not t.immortal:
		var max_c := _compute_hit_value(logic, u, skill, t, 9, true, part1, tp_factor, base_reports, val_cache, ctx.boss_output)
		var max_nc := _compute_hit_value(logic, u, skill, t, 9, false, part1, tp_factor, base_reports, val_cache, ctx.boss_output)
		var max_v := maxf(max_c, max_nc)
		if is_nan(max_v):
			ctx.boss_output.leave_action()
			logic._action_resources = prev_res
			return _fallback_invoke(logic, u, skill, t, total_hits)
		if max_v > 0.0:
			var max_safe := int(floorf((t.hp - 1.0) / max_v)) if t.hp > max_v else 0
			safe_count = clampi(max_safe, 0, total_hits)
			if safe_count < 2:
				ctx.boss_output.leave_action()
				logic._action_resources = prev_res
				return _fallback_invoke(logic, u, skill, t, total_hits)
	# 预校验至少 roll=1 正常（防止吸收／NaN／异常路径），异常时在消费任何随机数前无损退回逐段
	var probe_crit := cri_rate >= 1.0 or XStateEffects.force_critical
	var probe_v := _compute_hit_value(logic, u, skill, t, 1, probe_crit, part1, tp_factor, base_reports, val_cache, ctx.boss_output)
	if is_nan(probe_v):
		ctx.boss_output.leave_action()
		logic._action_resources = prev_res
		return _fallback_invoke(logic, u, skill, t, total_hits)

	var hp0 := t.hp
	var hp_sim := hp0
	var tp0 := t.tp
	var tp_sim := tp0
	var max_tp := t.max_tp()
	var mhp_den := maxf(t.mhp, 1.0)
	var tcr := t.tcr
	var rec_hp := 0.0
	var combo_hp := 0.0
	var last_v := 0.0
	var last_crit := false
	var any_nonzero := false
	var popups_budget := _take_popup_budget(logic, t, safe_count)
	var all_popups := []
	var bad := false
	var done_hits := 0

	for _i in safe_count:
		# 严格按原 _invoke → _apply → _formula_raw → apply_variance 的顺序消费随机流（保证逐位确定性）
		logic._float("reflection")
		logic._float("counter")
		logic._float("hit")
		logic._float("evade")
		var crit: bool = logic._float("critical") < cri_rate or XStateEffects.force_critical
		var roll := int(floorf(logic._rule().next_float("formula", str(SKILL_WANJIAN)) * 10.0))
		logic._rule().next_int_inclusive(0, 0, "variance_a")
		logic._rule().next_int_inclusive(0, 0, "variance_b")
		var v := _compute_hit_value(logic, u, skill, t, roll, crit, part1, tp_factor, base_reports, val_cache, ctx.boss_output)
		if is_nan(v):
			bad = true
			break
		if v == 0.0:
			crit = false
		hp_sim = maxf(0.0, hp_sim - v)
		rec_hp += floorf(maxf(0.0, v))
		combo_hp += v
		if v > 0.0:
			any_nonzero = true
			tp_sim = minf(max_tp, tp_sim + floorf(50.0 * v / mhp_den * tcr))
		last_v = v
		last_crit = crit
		if all_popups.size() < popups_budget:
			all_popups.append([v, crit])
		done_hits += 1

	var actual_loss := hp0 - hp_sim
	var was_light := ctx.light
	if LIGHT_EXTRA:
		ctx.light = true  # T766 A1：合批扣血免拍快照
	var race_mark := XRaceBattle.before_hp(logic, u, skill, t)
	var live_before := t.is_alive()
	ctx.boss_output.enter_settled(t, "hp")
	ctx.gain(t, "hp", -actual_loss)
	if actual_loss == 0.0 and any_nonzero:
		t.param_mark_dirty_resource()
	if tp_sim != tp0:
		ctx.silent_gain(t, "tp", tp_sim - tp0)
	ctx.boss_output.leave_settled()
	XRaceBattle.after_hp(logic, u, skill, t, race_mark)
	XHubris.after_hp(logic, u, t, actual_loss, hp0)
	XXuanBattle.note_target(t)
	ctx.light = was_light

	# 结果槽按最后一段写入，保持与逐段一致
	var res_slot := ctx.result(t)
	res_slot.hpAffected = true
	res_slot.hpDamage = last_v
	res_slot.critical = last_crit
	res_slot.success = true
	u.last_target_index = maxi(0, logic.enemies.find(t))

	var shown_last := res_slot.duplicate(true)
	var r := {
		"type": "hit",
		"user": u,
		"target": t,
		"skill": skill,
		"missed": false,
		"evaded": false,
		"critical": last_crit,
		"hp": last_v,
		"mp": 0.0,
		"tp": 0.0,
		"record_hp": rec_hp,
		"combo_hp": combo_hp,
		"combo_hits": done_hits,
		"added": [],
		"removed": [],
		"died": false,
		"result": shown_last,
		"started_popups": [],
		"started_split": 0,
		"popupQueue": XResourceContext.popup_queue(shown_last),
		"shown": {"hp": last_v, "mp": 0.0, "tp": 0.0},
		"user_popups": [],
		"user_died": false,
		"effectJournal": [],
		"formulaDiagnostic": "",
	}
	# 弹字拆分：前 (popups - 1) 个进 extra_popups，最后 1 个由主弹字展示；若额度为 0 则屏蔽主弹字
	if all_popups.is_empty():
		r["suppress_main_popup"] = true
	else:
		var last_p: Array = all_popups[-1]
		r.shown.hp = float(last_p[0])
		r.critical = bool(last_p[1])
		if all_popups.size() > 1:
			r["extra_popups"] = all_popups.slice(0, all_popups.size() - 1)

	ctx.publish()
	ctx.boss_output.leave_action()
	logic._action_resources = prev_res
	XNanoha.applied(logic, u, t, live_before, r)
	r.views = logic.views([t, u])

	last_batched_hits += done_hits
	last_batch_calls += 1

	var out := [r]
	var remain := total_hits - done_hits
	if remain > 0 or bad:
		out.append_array(_fallback_invoke(logic, u, skill, t, remain))
	return out


static func _fallback_invoke(logic: XBattleLogic, u: XBattler, skill: Dictionary, t: XBattler, count: int) -> Array:
	var out := []
	if count <= 0:
		return out
	var st_meta: Dictionary = logic.get_meta("_xiaoyao_act") if logic.has_meta("_xiaoyao_act") else {}
	var prev_light := bool(st_meta.get("light_fallback", false))
	if LIGHT_EXTRA and not st_meta.is_empty():
		st_meta["light_fallback"] = true
	for _i in count:
		if t.is_dead():
			break
		var got: Array = logic._invoke(u, skill, t)
		for x in got:
			if x is Dictionary and x.get("type") == "hit":
				_apply_popup_cap_to_hit(logic, x.target, x)
		out.append_array(got)
	if not st_meta.is_empty():
		st_meta["light_fallback"] = prev_light
	var last_idx := -1
	for idx in out.size():
		if out[idx] is Dictionary and out[idx].get("type") == "hit":
			last_idx = idx
	for idx in out.size():
		var x = out[idx]
		if x is Dictionary and x.get("type") == "hit":
			if idx != last_idx:
				x["compact_hit"] = true
			else:
				x.views = logic.views([x.target, u])
	return out
