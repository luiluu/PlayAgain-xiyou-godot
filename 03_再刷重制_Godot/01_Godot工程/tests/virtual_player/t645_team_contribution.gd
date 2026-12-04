extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## T502 编组入口的 D304 贡献探针。固定 D271 养成，同档同种子成对替换辅助位。

const SUPPORTS := [107, 175, 176, 177]
const GRADES := {"xunchang": "A", "jianxian": "A", "jiusi": "B", "lianyu": "C", "zhengdao": "D"}
const CASE_FLOOR := 36
const CASE_LINE := "war"
const SEEDS := [1, 2, 3]
const ROUND_LIMIT := 14  # T628 的对照观察窗上沿。到顶记超时，仍入样。
var difficulty_filter := ""
var guyu_fixture := false


class ContributionLogic extends VPLogic:
	var hp_damage := 0.0
	var own_bloom_damage := 0.0
	var own_bloom_casts := 0
	var trial_bloom := false
	var prime_bloom := false
	var bloom_reserve := 0.0

	func setup(troop: int, s: XState, random_context: XBattleRandom = null) -> void:
		super(troop, s, random_context)
		if not prime_bloom:
			return
		var g := XGuyu.active()
		if g == null:
			return
		XGuyu.add_e(g, XGuyu.reference_cap(g))
		bloom_reserve = XGuyu.reserve(g)
		XGuyu.flower_until = XGuyu.round + 1
		XGuyu._row(g)["spring_boost"] = true
		XGuyu.bloom(self, g)

	func _execute_hp_damage(u: XBattler, t: XBattler, value: float, drain: bool) -> float:
		var before := t.hp
		var result := super(u, t, value, drain)
		if t is XEnemy and u is XActor:
			hp_damage += maxf(0.0, before - t.hp)
		return result

	func gain_hp(b: XBattler, amount: float) -> void:
		var before := b.hp
		super(b, amount)
		if b is XEnemy and amount < 0 and XImportedBalance.acting_battler() is XActor:
			hp_damage += maxf(0.0, before - b.hp)

	func sequence_gain(t: XBattler, kind: String, value: float, subject: XBattler = null, resources: XResourceContext = null) -> float:
		var before := t.hp
		var result := super(t, kind, value, subject, resources)
		if kind == "HP" and t is XEnemy and subject is XActor:
			hp_damage += maxf(0.0, before - t.hp)
		return result

	func apply(u: XBattler, skill: Dictionary, t: XBattler) -> Dictionary:
		if not (u is XActor and int(u.actor_id) == XGuyu.ACTOR and int(skill.id) == XGuyu.BLOOM and t is XEnemy):
			return super(u, skill, t)
		var before := t.hp
		var original := XGuyu._bloom_power
		if trial_bloom:
			XGuyu._bloom_power *= 5.0 / 100.0
		var result := super(u, skill, t)
		XGuyu._bloom_power = original
		own_bloom_casts += 1
		own_bloom_damage += maxf(0.0, before - t.hp)
		return result


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t645_team_contribution"):  # T689：量数一律关测试模式，关不掉就拒跑
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_path = arg.trim_prefix("--out=")
		elif arg.begins_with("--difficulty="):
			difficulty_filter = arg.trim_prefix("--difficulty=")
		elif arg == "--guyu-bloom-fixture":
			guyu_fixture = true
		elif arg == "--no-t645":
			XTianqiBase.TUNE_T645 = false
			XTianqiSkills.reload_table()
	_run.call_deferred()


func _run() -> void:
	if guyu_fixture:
		difficulty_filter = "zhengdao"
	if difficulty_filter != "" and not GRADES.has(difficulty_filter):
		push_error("T645 未知难度：" + difficulty_filter)
		get_tree().quit(2)
		return
	preload("res://tests/xiyou_test_env.gd").isolate("t645_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t645_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	max_turns = 0 if guyu_fixture else ROUND_LIMIT
	teams_n = 4
	var results := []
	var failed := false
	for diff in GRADES:
		if difficulty_filter != "" and diff != difficulty_filter:
			continue
		var tpl: String = GRADES[diff]
		var team := _reference_team(tpl)
		if team.is_empty():
			push_error("T645 无有效 D271 基准队：" + diff)
			failed = true
			break
		for size in ([2] if guyu_fixture else [2, 4]):
			for sample in SEEDS:
				var sd := base_seed + _tpl_offset(tpl) + CASE_FLOOR * 1000 + _line_offset(CASE_LINE) + int(sample)
				var control := _sample(tmp_crown, tpl, diff, team, sd, size, 0, false)
				for actor_id in ([XGuyu.ACTOR] if guyu_fixture else SUPPORTS):
					var candidate := _sample(tmp_crown, tpl, diff, team, sd, size, actor_id, false)
					var pair := _pair(diff, size, sample, actor_id, control, candidate)
					# 到第一次本人绽放前两种规则完全相同；没触发时可以直接复用同场结果。
					if actor_id == XGuyu.ACTOR and not pair.has("error"):
						var proposal := candidate
						if int(candidate.own_bloom_casts) > 0:
							proposal = _sample(tmp_crown, tpl, diff, team, sd, size, actor_id, true)
						pair["guyu_proposal"] = _pair(diff, size, sample, actor_id, candidate, proposal)
						failed = failed or pair.guyu_proposal.has("error")
						if guyu_fixture and (int(candidate.own_bloom_casts) != 1 or int(proposal.own_bloom_casts) != 1):
							pair["error"] = "满储备夹具未实际触发一次本人绽放"
					failed = failed or pair.has("error")
					results.append(pair)
					print("T645_PAIR ", JSON.stringify(pair))
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var out := FileAccess.open(out_path, FileAccess.WRITE)
		if out == null:
			push_error("T645 无法写入量数文件")
			failed = true
		else:
			out.store_string(JSON.stringify({"floor": CASE_FLOOR, "line": CASE_LINE, "round_limit": max_turns, "tune": XTianqiBase.TUNE_T645, "guyu_fixture": guyu_fixture, "pairs": results}, "  "))
			out.close()
	print("T645_DONE pairs=%d errors=%s" % [results.size(), failed])
	get_tree().quit(2 if failed else 0)


func _reference_team(tpl: String) -> Dictionary:
	for team in _pick_template_teams(tpl):
		if not SUPPORTS.has(int(team.helper)) and not team.field.any(func(id): return SUPPORTS.has(int(id))):
			return team
	return {}


func _sample(crown: String, tpl: String, diff: String, team: Dictionary, sd: int, size: int, aid: int, trial: bool) -> Dictionary:
	_reset_crown_file(crown)
	var tinfo := team.duplicate(true)
	var lv := floor_level_cap(CASE_FLOOR)
	var roster: Dictionary
	for row in XTianqiBalance.data().difficulties:
		if str(row.key) == diff:
			roster = row.roster
			break
	var real_cap := int(roster.super_cap)
	var rng := {}
	if aid == 0:
		tinfo.t645_capture_helper = {}
	else:
		# 完整构造期还在四人阵容，先按完整阵容留一格；战前再按实际出战人数复原。
		roster.super_cap = real_cap + 1
		rng = team.t645_helper_roll
		tinfo.field[3] = aid
	var built := _build_d271_state(tpl, diff, tinfo, CASE_FLOOR, lv, CASE_LINE, sd, rng)
	if aid == 0:
		team.t645_helper_roll = tinfo.t645_capture_helper
	var s: XState = built.state
	if size == 2:
		# 用基准队第一名非超强队友做合法持武者，双人无助力。
		var partner: int = tinfo.field.filter(func(id): return int(id) != int(tinfo.field[3]) and not XTianqiSkills.is_super(int(id), true))[0]
		for i in 3:
			if int(s.battle_slots[i]) != partner:
				s.set_battle_slot(i, 0)
		s.set_battle_slot(4, 0)
	if aid == 177:
		XXuanChart.set_control(s, s.actor(aid), "auto")
	var lineup := s.battle_slots.duplicate()
	var required := lineup.slice(0, 4).filter(func(id): return int(id) > 0 and XTianqiSkills.is_super(int(id), true)).size()
	roster.super_cap = maxi(real_cap, required)
	var logic := ContributionLogic.new()
	logic.trial_bloom = trial
	logic.prime_bloom = guyu_fixture and aid == XGuyu.ACTOR
	var result := _fight_d271_floor(s, CASE_FLOOR, CASE_LINE, sd, logic)
	roster.super_cap = real_cap
	result["lineup"] = lineup
	result["counterfactual"] = required > real_cap
	result["hp_damage"] = roundi(logic.hp_damage)
	result["own_bloom_damage"] = roundi(logic.own_bloom_damage)
	result["own_bloom_casts"] = logic.own_bloom_casts
	if logic.prime_bloom:
		result["bloom_reserve"] = roundi(logic.bloom_reserve)
	if logic.actors.map(func(a): return int(a.actor_id)) != lineup.slice(0, 4).filter(func(id): return int(id) > 0):
		result["error"] = "实战出战栏与计划不符"
	return result


static func _pair(diff: String, size: int, sample: int, aid: int, base: Dictionary, candidate: Dictionary) -> Dictionary:
	var pair := {"difficulty": diff, "size": size, "seed": sample, "actor": aid, "base": base, "candidate": candidate}
	if base.has("error") or candidate.has("error"):
		pair["error"] = str(base.get("error", candidate.get("error")))
	elif base.aborted or candidate.aborted:
		pair["excluded"] = "事件中止"
	elif base.opening_enemies != candidate.opening_enemies:
		pair["error"] = "对照双方入场敌人不一致"
	else:
		pair["damage_delta"] = int(candidate.hp_damage) - int(base.hp_damage)
	return pair
