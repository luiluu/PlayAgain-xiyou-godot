extends "res://tests/virtual_player/t867_boss_bench.gd"
## 【小A·T984】全员重量 · 组 B 台子（首领实战＋生存底数＋T945 九死/银角/四骑士＋屠苏璇 13 级护盾＋奈叶 2×2 实战对照＋T978 吸血统计）。
## 复用 t867_boss_bench 口径，不改游戏逻辑。
## 改动说明（返修 1）：
## - P2-1：护盾回合数按来源拆算，只把本人招式挂出的账本护盾计入 self_shield_turns / self_team_shield_turns，另记 shield_sources 与 native_shield_turns；
## - P2-3：酒剑仙(78)、金狐(98) 已在 REP_ACTORS 中，不再在默认计划里作为 t878 专项重复跑（仍兼容手动传 --suite=t878）；
## - P2-4：新增 suite=nanoha2x2，补齐奈叶 2×2（1400/500 vs 900/300 × 凤霞 10% vs 5%）首领实战同种子配对对照。
## 参数：
##   --suite=rep|t945|shield|nanoha2x2|t878（默认 rep）  --part=k-n  --actors=...  --floors=28,31,36  --seeds=1-5  --max-turns=25
##   --allow-pre-merge（未合 T977/T978/T718 时允许跑基线，缺字段记 null 不按 0 算）  --out=<json>

const PF := preload("res://tests/virtual_player/t984_preflight.gd")

## 44 位代表角色：36 位直伤（覆盖三档与清账重点离群人，已包含 78 酒剑仙、98 金狐），最后一行 8 位纯奶纯辅（返修 6；汇总里看治疗、护盾、增益，不判直伤）
const REP_ACTORS := [
	1, 9, 18, 21, 48, 49, 54, 60, 78, 89, 93, 95, 97, 98, 99, 102, 107, 108,
	147, 152, 156, 167, 168, 169, 170, 171, 172, 173, 174, 176, 177, 179, 180, 181, 182, 183,
	16, 31, 34, 40, 44, 56, 81, 117,
]
const T945_TEAMS := [
	{"name": "t0", "field": [163, 122, 131, 100], "roles": ["输出", "输出", "坦克", "辅助"], "helper": 106},
	{"name": "t1", "field": [91, 25, 5, 100], "roles": ["输出", "输出", "输出", "辅助"], "helper": 131},
	{"name": "t2", "field": [60, 128, 123, 100], "roles": ["坦克", "输出", "输出", "辅助"], "helper": 131},
]

var suite := "rep"
var allow_pre_merge := false
var part := [0, 1]
var seed_single := 0


class BossBench extends Bench:
	var lifesteal_heal := 0.0
	var max_shield := 0.0
	var max_self_shield := 0.0
	var shield_turns := 0            # 仅统计本人招式施加的账本盾存在回合数（P2-1）
	var self_team_shield_turns := 0  # 全队任意成员存在本人招式施加的账本盾的回合数（含给队友的护盾）
	var total_shield_turns := 0      # 原生盾＋所有来源账本盾存在回合数（仅参考）
	var native_shield_turns := 0     # 原生护盾（多来自装备/词条/宝珠）存在回合数
	var shield_sources := {}         # source -> {"turns": int, "max": int}
	var back := 0.0
	var focus_actor: XActor = null
	var sealed := {}         # 本人被封的回合：被控跳过，或身上有封住技能类别的状态（梦魇、沉默），T1028
	var phoenix := false     # 奈叶 2×2：开战就挂凤霞姿态（智能选招不会主动放 5689，不挂的话 10%／5% 两格逐位相同）
	var phoenix_turns := 0   # 回合开始时姿态还在身上的回合数，要等于总回合数

	func _is_self_skill_shield(row: Dictionary) -> bool:
		var src := str(row.get("source", ""))
		return int(row.get("owner", 0)) == focus and not src.begins_with("abyss.") and float(row.get("amount", 0.0)) > 0.0

	func start_turn() -> void:
		if phoenix and turn == 0:
			focus_actor.add_state(XNanoha.PHOENIX)
			focus_actor.param_mark_dirty()
			focus_actor.refresh_passive()
		super()
		if phoenix and (focus_actor.is_dead() or focus_actor.state_ids.has(XNanoha.PHOENIX)):
			phoenix_turns += 1
		if focus_actor != null and focus_actor.is_alive():
			var tot := XBattleEval.shield_points(focus_actor, true)
			if tot > 0.0:
				total_shield_turns += 1
				max_shield = maxf(max_shield, tot)
			if float(focus_actor.shield) > 0.0:
				native_shield_turns += 1
			var self_amt := 0.0
			for r in XShieldLedger.rows(focus_actor):
				var amt := float(r.get("amount", 0.0))
				if amt <= 0.0:
					continue
				var src := str(r.get("source", "unknown"))
				if not shield_sources.has(src):
					shield_sources[src] = {"turns": 0, "max": 0}
				shield_sources[src].turns = int(shield_sources[src].turns) + 1
				shield_sources[src].max = maxi(int(shield_sources[src].max), roundi(amt))
				if _is_self_skill_shield(r):
					self_amt += amt
			if self_amt > 0.0:
				shield_turns += 1
				max_self_shield = maxf(max_self_shield, self_amt)
			var team_has := false
			for m in actors:
				if not m.is_alive():
					continue
				for r in XShieldLedger.rows(m):
					if _is_self_skill_shield(r):
						team_has = true
						var src_t := str(r.get("source", "unknown"))
						var amt_t := float(r.get("amount", 0.0))
						if not shield_sources.has(src_t):
							shield_sources[src_t] = {"turns": 0, "max": 0}
						shield_sources[src_t].turns = int(shield_sources[src_t].turns) + 1
						shield_sources[src_t].max = maxi(int(shield_sources[src_t].max), roundi(amt_t))
						max_self_shield = maxf(max_self_shield, amt_t)
			if team_has:
				self_team_shield_turns += 1

	func act(u: XBattler, skill, target) -> Array:
		var enemy_hp0 := float(u.hp) if u is XEnemy else 0.0
		var self_hp0 := float(u.hp) if (u is XActor and int(u.actor_id) == focus) else 0.0
		var is_offense := skill is Dictionary and XSmartAI.for_opponent(skill) and int(skill.get("damage", {}).get("type", 0)) in [1, 5]
		var mute: bool = u is XActor and int(u.actor_id) == focus and u.state_ids.any(func(x): return XDB.rec("States", int(x)).get("traits", []).any(func(t): return int(t.code) == 42))
		var logs: Array = super(u, skill, target)
		if u is XActor and int(u.actor_id) == focus and (mute or logs.any(func(x): return x is Dictionary and str(x.get("type", "")) == "skip")):
			sealed[turn] = true
		if u is XEnemy:
			back += maxf(0.0, enemy_hp0 - maxf(0.0, float(u.hp)))
		if u is XActor and int(u.actor_id) == focus and is_offense:
			lifesteal_heal += maxf(0.0, float(u.hp) - self_hp0)
		return logs


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--suite="):
			suite = a.substr(8)
		elif a == "--allow-pre-merge":
			allow_pre_merge = true
		elif a.begins_with("--part="):
			part = Array(a.substr(7).split("-")).map(func(x): return int(x))
		elif a.begins_with("--seed="):
			seed_single = int(a.substr(7))
	super()
	if seed_single > 0:
		seeds = [seed_single]


func _equip_actor(s: XState, a: XActor, tpl: String, diff: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, preferred_weapon := "") -> Array:
	var out: Array = super(s, a, tpl, diff, role, f, lv, rng, qstream, preferred_weapon)
	if int(a.actor_id) == 147:
		for sid in [10547, 10494, 10485, 10486, 10487, 10488, 10546, 10482, 10548]:
			a.learn_skill(sid)
		for v in range(1580, 1590):
			s.set_variable(v, 1)
	if suite == "shield" and int(a.actor_id) in [176, 177]:
		# 13 级护盾常驻专项：把主招等级拉至 13 级
		for sid in a.skill_ids:
			a.mastery_levels[int(sid)] = 13
	a.param_mark_dirty()
	a.refresh_passive()
	return out


func _build_cases() -> Array:
	var cases := []
	if suite == "rep":
		var list: Array = actors_arg if not actors_arg.is_empty() else REP_ACTORS.duplicate()
		list = range(list.size()).filter(func(i): return i % int(part[1]) == int(part[0])).map(func(i): return list[i])
		for id in list:
			var mates := MATES.map(func(m): return m if m != int(id) else 12)
			var helper := HELPER if int(id) != HELPER else 12
			cases.append({"case": "a%d" % int(id), "focus": int(id), "diff": "lianyu", "tpl": "C", "floors": floors, "tinfo": {"field": [int(id)] + mates, "roles": ROLES, "helper": helper}})
	elif suite == "t945":
		var t_list: Array = teams_arg if not teams_arg.is_empty() else [0, 1, 2]
		for ti in t_list:
			cases.append({"case": "t945_j_t%d" % int(ti), "focus": 0, "diff": "jiusi", "tpl": "B", "floors": [20, 28], "tinfo": T945_TEAMS[int(ti)].duplicate(true)})
			cases.append({"case": "t945_l_t%d" % int(ti), "focus": 0, "diff": "lianyu", "tpl": "C", "floors": [26, 36], "tinfo": T945_TEAMS[int(ti)].duplicate(true)})
	elif suite == "shield":
		var s_list: Array = actors_arg if not actors_arg.is_empty() else [176, 177]
		for id in s_list:
			var mates := [102, 13, 120]
			cases.append({"case": "sh%d" % int(id), "focus": int(id), "diff": "lianyu", "tpl": "C", "floors": floors, "tinfo": {"field": [int(id)] + mates, "roles": ROLES, "helper": HELPER}})
	elif suite == "nanoha2x2":
		# 奈叶 2×2 首领实战同种子配对对照（成长 1400/500 vs 900/300 × 凤霞 10% vs 5%，28/31 层）
		var n_floors := floors if Array(OS.get_cmdline_user_args()).any(func(x): return str(x).begins_with("--floors=")) else [28, 31]
		var mates := MATES.map(func(m): return m if m != 108 else 12)
		for grow in [[1400, 500], [900, 300]]:
			for ph in [10, 5]:
				cases.append({
					"case": "n108_g%d_%d_p%d" % [grow[0], grow[1], ph],
					"focus": 108, "diff": "lianyu", "tpl": "C", "floors": n_floors,
					"tinfo": {"field": [108] + mates, "roles": ROLES, "helper": HELPER},
					"nanoha_grow": grow, "nanoha_ph": ph,
				})
	elif suite == "t878":
		var a_list: Array = actors_arg if not actors_arg.is_empty() else [78, 98]
		for id in a_list:
			var mates := MATES.map(func(m): return m if m != int(id) else 12)
			cases.append({"case": "t878_a%d" % int(id), "focus": int(id), "diff": "lianyu", "tpl": "C", "floors": floors, "tinfo": {"field": [int(id)] + mates, "roles": ROLES, "helper": HELPER}})
	return cases


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t984_b_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t984_b_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown

	# 前置新字段检查（严格模式缺失直接报错退出 2）
	_reset_crown_file(crown)
	var probe_s: XState = _build_state("C", "lianyu", {"field": [1, 102, 13, 120], "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", 20261229).state
	XState._become_current(probe_s)
	var pf := PF.enforce(probe_s, allow_pre_merge, "group_b")
	if not bool(pf.ok) and not allow_pre_merge:
		_cleanup_crown(crown, prev)
		if out_path != "":
			var dir := out_path.get_base_dir()
			if dir != "":
				DirAccess.make_dir_recursive_absolute(dir)
			var fh := FileAccess.open(out_path, FileAccess.WRITE)
			if fh != null:
				fh.store_string(JSON.stringify({"group": "B", "suite": suite, "preflight": pf, "rows": [], "err": "preflight_failed"}, " "))
				fh.close()
		get_tree().quit.call_deferred(2)
		return

	var gdata: Dictionary = XTianqiGrowth.data()
	var nflat: Dictionary = gdata.actors.nanoha.flat
	var saved_nhp = nflat["0"]
	var saved_nmp = nflat["1"]
	var saved_nph := XNanoha.PHOENIX_RATE

	var cases := _build_cases()
	var rows := []
	for c in cases:
		if c.has("nanoha_grow"):
			nflat["1"] = int(c.nanoha_grow[0])
			nflat["0"] = int(c.nanoha_grow[1])
			XNanoha.PHOENIX_RATE = float(c.nanoha_ph) / 100.0
		for fl in c.floors:
			for sd in seeds:
				var t0 := Time.get_ticks_msec()
				_reset_crown_file(crown)
				var ln: String = lines[(int(sd) - 1) % 4]
				var bs := 20261229 + int(fl) * 1000 + int(sd)
				var built := _build_state(str(c.tpl), str(c.diff), c.tinfo.duplicate(true), int(fl), floor_level_cap(int(fl)), ln, bs)
				var s: XState = built.state
				if c.has("nanoha_grow"):
					var G := XTianqiGrowth
					var nr := G.actor_row(G.NANOHA)
					var cnt := float(nr.get("base", 0)) + G.cumulative(24) * float(nr.get("share", 0))
					var book: Dictionary = s.flags.get(G.NANOHA_FLAG, {})
					book["108"] = cnt
					s.flags[G.NANOHA_FLAG] = book
					var na: XActor = s.actor(108)
					na.param_mark_dirty()
					na.refresh_passive()
					na.recover_all()
				var L := BossBench.new()
				L.focus = int(c.focus)
				if int(c.focus) > 0:
					L.focus_actor = s.actor(int(c.focus))
				L.phoenix = c.has("nanoha_grow")
				var r := _fight_d271_floor(s, int(fl), ln, bs, L)
				var turns := maxi(1, int(r.turns))
				L.mark()
				var team := L.total()
				var ab_raw = r.get("aborted", "")
				var ab_str := "" if (ab_raw == null or (ab_raw is bool and not ab_raw)) else str(ab_raw)
				var row := {
					"suite": suite, "case": c.case, "focus": int(c.focus), "diff": c.diff, "floor": int(fl), "seed": int(sd), "line": ln,
					"won": bool(r.won), "lost": bool(r.get("lost", false)), "turns": int(r.turns),
					"aborted": ab_str, "err": str(r.get("error", "")),
					"hp0": r.get("enemy_hp0", 0), "left": r.get("enemy_hp_left_pct", 0), "deaths": int(r.deaths),
					"focus_dpt": roundi(float(L.dmg.get(int(c.focus), 0.0)) / turns),
					"team_dpt": roundi(team / turns),
					"heal_per_turn": roundi(L.heal / turns),
					"lifesteal_per_turn": roundi(L.lifesteal_heal / turns) if bool(pf.details.get("t978_lifesteal", false)) else null,
					"lifesteal_raw_per_turn": roundi(L.lifesteal_heal / turns),
					"max_shield": roundi(L.max_self_shield), "shield_turns": L.shield_turns,
					"self_team_shield_turns": L.self_team_shield_turns,
					"total_shield_turns": L.total_shield_turns, "native_shield_turns": L.native_shield_turns,
					"max_total_shield": roundi(L.max_shield), "shield_sources": L.shield_sources,
					"back": roundi(L.back), "sealed": L.sealed.size(), "acts": L.acts, "casts": L.casts,
					"ms": Time.get_ticks_msec() - t0,
				}
				if c.has("nanoha_grow"):
					row["grow_mp"] = int(c.nanoha_grow[0])
					row["grow_hp"] = int(c.nanoha_grow[1])
					row["phoenix_pct"] = int(c.nanoha_ph)
					row["phoenix_turns"] = L.phoenix_turns
					if L.phoenix_turns < int(r.turns):
						row.err = "phoenix_dropped:%d/%d" % [L.phoenix_turns, int(r.turns)]
				rows.append(row)
				print("T984_B|%s|f=%d|s=%d|won=%s|t=%d|fdpt=%d|tdpt=%d|self_sh=%d|team_sh=%d|ab=%s" % [c.case, int(fl), int(sd), str(row.won), row.turns, row.focus_dpt, row.team_dpt, row.shield_turns, row.self_team_shield_turns, row.aborted])
	nflat["0"] = saved_nhp
	nflat["1"] = saved_nmp
	XNanoha.PHOENIX_RATE = saved_nph
	_cleanup_crown(crown, prev)
	if out_path != "":
		var dir := out_path.get_base_dir()
		if dir != "":
			DirAccess.make_dir_recursive_absolute(dir)
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		if fh != null:
			fh.store_string(JSON.stringify({"group": "B", "suite": suite, "preflight": pf, "pre_merge_missing": pf.get("missing", []), "rows": rows}, " "))
			fh.close()
	print("T984_B_DONE|suite=%s|rows=%d" % [suite, rows.size()])
	get_tree().quit.call_deferred(0)
