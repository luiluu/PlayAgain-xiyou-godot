extends "res://tests/virtual_player/t867_boss_bench.gd"
## 【小A·T984】自动战斗放招审计（只读诊断，不改游戏逻辑）：
## - 逐人搭 4 人炼狱满配队（被测人＋固定队友 102/13/120，助力 6），在 1 敌、3 敌木桩（高血＋31 层守层者标准物抗/魔抗＋微弱攻击）上跑 N 回合自动战斗。
## - 记录该角色全部主动/改写/普攻招的施放次数（direct=直接选中、total=含追放/强制）、通过 legal 的回合数、被拦原因、估伤与最高分。
## - 参数：--actors=168,170,171,174（留空跑全 155 开放角色） --foes=1,3 --turns=12 --seed=1 --detail --robe --out=<json>

const CT := preload("res://tests/virtual_player/c_tier.gd")

var audit_foes := [1, 3]
var audit_turns := 12
var audit_seed := 1
var audit_detail := false
var audit_robe := false
var audit_part := [0, 1]


class AuditLogic extends Bench:
	var direct_casts := {}
	var all_casts := {}
	var diag_stats := {}  # sid -> {legal, blocked, max_score, best_other_score, best_other_id, max_exp, last_reason}
	var audit_ids: Array = []
	var detail := false

	func _note_skill(sid: int) -> Dictionary:
		if not diag_stats.has(sid):
			diag_stats[sid] = {"legal": 0, "blocked": {}, "max_score": -1.0, "best_other_score": -1.0, "best_other_id": 0, "max_exp": 0.0, "max_rep": 0.0}
		return diag_stats[sid]

	func _block_reason(ai: XSmartAI, a: XActor, rec: Dictionary) -> String:
		if rec.is_empty():
			return "empty"
		var id := int(rec.get("id", 0))
		if XSmartAI.scope_of(rec) == 0:
			return "scope0"
		if str(rec.get("note", "")).containsn("<hide in battle>"):
			return "hide_in_battle"
		if XNanoha.ai_skip(a, rec):
			return "nanoha_skip"
		var in_list := ai.skill_list().any(func(s): return int(s.id) == id)
		var is_atk := int(a.attack_skill_id()) == id
		if not in_list and not is_atk:
			if not a.skill_ids.has(id):
				return "not_learned"
			return "not_in_skill_list"
		if not XHangUpAuto.wtype_ok(a, rec):
			return "wtype"
		if a.cooldown_left(id) > 0:
			return "cooldown"
		var c := skill_cost(a, rec)
		if a.mp < float(c.mp):
			return "mp"
		if a.tp < float(c.tp):
			return "tp"
		if not XMira.meets(a, rec):
			return "meets_mira"
		if not XToji.meets(a, rec):
			return "meets_toji"
		if not XYomiJingliu.meets(a, rec):
			return "meets_jingliu"
		if not XYunshang.meets(a, rec, self):
			return "meets_yunshang"
		if not XTianqiSkills.meets(a, rec):
			return "meets_tq"
		if not can_use(a, rec):
			return "can_use_other"
		for e in rec.get("effects", []):
			if int(e.code) == 44:
				var dt := int(rec.get("damage", {}).get("type", 0))
				if not (XSmartAI.tq_on() and XSmartAI.tq_ce_ok(rec, dt, int(e.dataId))) and not (dt in [1, 2, 5, 6] and XSmartAI.useful_common_event(int(e.dataId))):
					return "ce_blocked"
		return "legal_other"

	func auto_battle_action(a: XActor) -> Array:
		if int(a.actor_id) != focus:
			return [XDB.rec("Skills", GUARD_SKILL), a]
		return _audit_turn(a)

	func _audit_turn(a: XActor) -> Array:
		XActor.read_begin()
		var still := XSmartAI.preview_on()
		if still:
			XEnemy.still_begin()
		var ai := XSmartAI.new(self, a)
		var pick := ai._choose(false, false)
		var best_id := int(pick.get("skill", {}).get("id", 0))
		var best_sc := float(pick.get("score", 0.0))
		var ctx := ai.context
		var foes: Array = alive(enemies)
		if ctx.is_empty():
			if still:
				XEnemy.still_end()
			XActor.read_end()
			var sk0 = pick.get("skill")
			if sk0 is Dictionary and not sk0.is_empty():
				return [sk0, pick.get("target")]
			return [a.attack_skill(), foes[0] if not foes.is_empty() else a]
		var list_ids := {}
		for s in ai.skill_list():
			list_ids[int(s.id)] = true
		var atk_id := int(a.attack_skill_id())
		var lines := []
		for sid in audit_ids:
			var st := _note_skill(sid)
			var rec := XDB.rec("Skills", sid)
			var in_cand: bool = list_ids.has(sid) or sid == atk_id
			var ok: bool = in_cand and ai.legal(rec, false)
			if not ok:
				var reason := _block_reason(ai, a, rec)
				st.blocked[reason] = int(st.blocked.get(reason, 0)) + 1
				if detail:
					lines.append("%d(%s):BLK[%s]" % [sid, str(rec.get("name", "")), reason])
				continue
			st.legal = int(st.legal) + 1
			var ev := ai.valued(rec, false)
			var dr := ai.directed(rec, false)
			var sr := ai.score_candidate(ev, false, ctx, dr)
			var sc := float(sr.score)
			var exp_d := 0.0
			var rep := 0.0
			if not foes.is_empty() and XSmartAI.for_opponent(dr) and int(ev.get("damage", {}).get("type", 0)) in [1, 5]:
				exp_d = ai.total_damage(ev, foes, dr)
				var parts := ai._parts(a, foes[0], ev)
				rep = float(parts.get("repeats", 0.0))
			if sc > float(st.max_score):
				st.max_score = sc
				st.best_other_score = best_sc
				st.best_other_id = best_id
			if exp_d > float(st.max_exp):
				st.max_exp = exp_d
			if rep > float(st.max_rep):
				st.max_rep = rep
			if detail:
				lines.append("%d(%s):sc=%.0f/dmg=%.0f/rep=%.1f" % [sid, str(rec.get("name", "")), sc, exp_d, rep])
		if still:
			XEnemy.still_end()
		XActor.read_end()
		if detail:
			print("T984_D|a=%d|t=%d|foes=%d|mp=%.0f|tp=%.0f|pick=%d(%.0f)|%s" % [focus, turn, foes.size(), a.mp, a.tp, best_id, best_sc, " ; ".join(PackedStringArray(lines))])
		var sk = pick.get("skill")
		if sk is Dictionary and not sk.is_empty():
			return [sk, pick.get("target")]
		return [a.attack_skill(), foes[0] if not foes.is_empty() else a]

	func act(u: XBattler, skill, target) -> Array:
		if u is XActor and int(u.actor_id) == focus and skill is Dictionary:
			var sid := int(skill.get("id", 0))
			direct_casts[sid] = int(direct_casts.get(sid, 0)) + 1
		return super(u, skill, target)

	func execute(u: XBattler, skill: Dictionary, target: XBattler = null, forcing := false, streaming := false) -> Array:
		if u is XActor and int(u.actor_id) == focus and not XBattleLogic.is_item(skill):
			var sid := int(skill.get("id", 0))
			all_casts[sid] = int(all_casts.get(sid, 0)) + 1
		return super(u, skill, target, forcing, streaming)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foes="):
			audit_foes = Array(a.substr(7).split(",", false)).map(func(x): return int(x))
		elif a.begins_with("--turns="):
			audit_turns = int(a.substr(8))
		elif a.begins_with("--seed="):
			audit_seed = int(a.substr(7))
		elif a == "--detail":
			audit_detail = true
		elif a == "--robe":
			audit_robe = true
		elif a.begins_with("--part="):
			audit_part = Array(a.substr(7).split("-")).map(func(x): return int(x))
	super()


func _equip_actor(s: XState, a: XActor, tpl: String, diff: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, preferred_weapon := "") -> Array:
	var out: Array = super(s, a, tpl, diff, role, f, lv, rng, qstream, preferred_weapon)
	var id := int(a.actor_id)
	if id == 147:
		for sid in [10547, 10494, 10485, 10486, 10487, 10488, 10546, 10482, 10548]:
			a.learn_skill(sid)
		for v in range(1580, 1590):
			s.set_variable(v, 1)
	if audit_robe and id == XYunshang.ACTOR:
		s.gain_gear("armor", XYunshang.ROBE_FIRST, 1)
		XEquipment.change(s, a, a.equip_slots().find(4), s.gear[s.gear.size() - 1])
	a.param_mark_dirty()
	a.refresh_passive()
	return out


func _roster() -> Array:
	var out := []
	for tier in [XTier.WEAK, XTier.STRONG, XTier.SUPER]:
		for id in XTianqiSkills.ids(tier, true):
			if not XTianqi._disabled(int(id)) and not out.has(int(id)):
				out.append(int(id))
	out.sort()
	return out


## 收集该角色全部应查技能（学会的＋改写表里归属本人的＋普攻＋甚尔主招＋云裳山河击）
func _actor_skills_to_audit(a: XActor) -> Array:
	var id := int(a.actor_id)
	var seen := {}
	var rw_skills: Dictionary = XTianqiSkills.data().get("skills", {})
	for k in rw_skills:
		var spec = rw_skills[k]
		if spec is Dictionary and int(spec.get("actor", 0)) == id:
			seen[int(k)] = true
	for s in a.skills():
		var sid := int(s.get("id", 0))
		if int(s.get("occasion", 0)) <= 1 and int(s.get("scope", 0)) > 0:
			seen[sid] = true
	seen[int(a.attack_skill_id())] = true
	if id == XToji.ACTOR:
		for sid in XToji.MAIN + XToji.SWITCH:
			seen[sid] = true
	if id == XYunshang.ACTOR:
		seen[XYunshang.MOUNTAIN] = true
	var out := seen.keys()
	out.sort()
	return out


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t984_audit_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t984_audit_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown
	XTianqiSkills.data()
	var todo: Array = actors_arg.duplicate()
	if todo.is_empty():
		todo = _roster()
	todo = range(todo.size()).filter(func(i): return i % int(audit_part[1]) == int(audit_part[0])).map(func(i): return todo[i])
	var all_rows := []
	var t_start := Time.get_ticks_msec()
	for aid in todo:
		var t0 := Time.get_ticks_msec()
		var mates := MATES.map(func(m): return m if m != aid else 12)
		var helper := HELPER if aid != HELPER else 12
		var tinfo := {"field": [aid] + mates, "roles": ROLES, "helper": helper}
		var per_foe := {}
		for n_foes in audit_foes:
			_reset_crown_file(crown)
			var bs := 20261229 + int(aid) * 100 + int(n_foes) * 10 + audit_seed
			var s: XState = _build_state("C", "lianyu", tinfo.duplicate(true), 31, floor_level_cap(31), "war", bs).state
			XState._become_current(s)
			var a: XActor = s.actor(aid)
			var audit_ids := _actor_skills_to_audit(a)
			var L := AuditLogic.new()
			L.focus = aid
			L.audit_ids = audit_ids
			L.detail = audit_detail
			seed(bs)
			RF.open_dummy(L, CT.dummy_troop(n_foes), s, XBattleRandom.create(XRandomStream.hex64(bs)))
			L.auto = true
			var ds: Array = L.alive(L.enemies).slice(0, n_foes)
			for e in L.enemies:
				if not ds.has(e):
					e.hp = 0.0
					e.add_state(1)
			for d in ds:
				d.add_param(0, 1e11 - float(d.param(0)))
				K._pin_def(d)
				# 留极微弱攻击让受击/蓄势/TP增长自然发生而不致死
				d.add_param(2, 500.0 - float(d.param(2)))
				d.add_param(4, 500.0 - float(d.param(4)))
				d.param_mark_dirty()
				d.param_refresh()
				d.hp = d.mhp
			_drain(L, L.troop_events())
			for r in audit_turns:
				for d in ds:
					d.hp = d.mhp
				for m in L.actors:
					if m.is_alive():
						if m.hp < m.mhp * 0.7:
							m.hp = m.mhp
						m.mp = m.mmp
						# 每回合补充基础 TP（模拟正常战斗循环里高费大招可达性）
						if r > 0 and is_same(m, a):
							m.tp = minf(m.max_tp(), m.tp + 20.0)
				L.start_turn()
				L.take_turn_start_logs()
				_drain(L, L.troop_events())
				for _step in 60:
					if L.is_over():
						break
					var u = L.next_subject()
					if u == null:
						break
					if u is XActor:
						var act_pick := L.auto_battle_action(u)
						L.act(u, act_pick[0], act_pick[1])
						_drain(L, [])
					else:
						# 木桩摸一下被测人（触发受击TP、云裳山河蓄势等）
						L.act(u, XDB.rec("Skills", 1), a)
						_drain(L, [])
				if L.is_over():
					break
				L.end_turn()
				_drain(L, L.troop_events(null, true))
			L.end_battle(0)
			var skills_out := {}
			for sid in audit_ids:
				var rec := XDB.rec("Skills", sid)
				var st: Dictionary = L.diag_stats.get(sid, {"legal": 0, "blocked": {}, "max_score": -1.0, "best_other_score": -1.0, "best_other_id": 0, "max_exp": 0.0, "max_rep": 0.0})
				skills_out[str(sid)] = {
					"dtype": int(rec.get("damage", {}).get("type", 0)),
					"scope": int(rec.get("scope", 0)),
					"tp": int(rec.get("tpCost", 0)),
					"direct": int(L.direct_casts.get(sid, 0)),
					"total": int(L.all_casts.get(sid, 0)),
					"legal": int(st.legal),
					"blocked": st.blocked,
					"max_score": roundi(float(st.max_score)),
					"best_other_score": roundi(float(st.best_other_score)),
					"best_other_id": int(st.best_other_id),
					"max_exp": roundi(float(st.max_exp)),
					"max_rep": snappedf(float(st.max_rep), 0.1),
				}
			per_foe[str(n_foes)] = {"turns": L.turn, "acts": int(L.acts.get(aid, 0)), "direct": L.direct_casts, "all": L.all_casts, "skills": skills_out}
		var t_raw := XTianqiSkills.tier_of(aid, true)
		var t_en := "super" if t_raw == XTier.SUPER else ("strong" if t_raw == XTier.STRONG else "weak")
		var row := {"actor": aid, "tier": t_en, "foes": per_foe, "ms": Time.get_ticks_msec() - t0}.merged(RF.row())
		all_rows.append(row)
		var z := []
		for sid_s in per_foe[str(audit_foes[0])].skills:
			var sk0: Dictionary = per_foe[str(audit_foes[0])].skills[sid_s]
			var tot_c := 0
			for nf in audit_foes:
				tot_c += int(per_foe[str(nf)].skills[sid_s].total)
			if tot_c == 0 and int(sk0.dtype) in [1, 5]:
				z.append("%s" % sid_s)
		print("T984_AUDIT|a=%d|acts=%s|zero_dmg=%s|ms=%d" % [aid, str(audit_foes.map(func(nf): return per_foe[str(nf)].acts)), str(z), row.ms])
	_cleanup_crown(crown, prev)
	if out_path != "":
		var dir := out_path.get_base_dir()
		if dir != "":
			DirAccess.make_dir_recursive_absolute(dir)
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"actors": all_rows, "turns": audit_turns, "foes": audit_foes, "seed": audit_seed, "robe": audit_robe, "ms": Time.get_ticks_msec() - t_start}, " "))
			f.close()
		else:
			push_error("T984_AUDIT cannot open out_path: %s" % out_path)
	print("T984_AUDIT_DONE|count=%d|ms=%d" % [all_rows.size(), Time.get_ticks_msec() - t_start])
	get_tree().quit.call_deferred(0)
