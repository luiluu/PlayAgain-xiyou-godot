extends Node
## T775（D342）可复现量数探针：西游档黄泉 Y1（免反击）与渡鸦 R2（高难蓝耗封顶×2.0＋回蓝调整）
## 用法（项目根目录执行）：
##   00_项目管理/交付截图/luiluu_xa-t775/run_bench.sh
## 或直接运行：
##   03_再刷重制_Godot/07_开发环境/godot --headless --audio-driver Dummy \
##     --path 03_再刷重制_Godot/01_Godot工程 res://tests/virtual_player/t775_bench.tscn \
##     -- --out "$PWD/00_项目管理/交付截图/luiluu_xa-t775/t775_bench_result.json"

const TestEnv = preload("res://tests/xiyou_test_env.gd")
const HIGH_DIFF_SKILLS := [8106, 8107, 8108, 8109, 8110]
const SEEDS := [1, 2, 3]
const YOMI_SKILLS := [10171, 10172, 10173, 10174, 10175, 10176, 10177, 10178, 10179, 10180, 10181, 10182, 10183, 10184, 10185, 10186]
const KUANGDAO_PRIORITY := [6039, 6028, 6026, 6025, 6024, 6023, 6022, 6021]
const RAVEN_WRONG_PRIORITY := [10127, 10125, 10126, 10124, 10123, 10122]


func _ready() -> void:
	_run.call_deferred()


func _equip_in_slot(a: XActor, eq: Dictionary) -> void:
	var etype := int(eq.get("etypeId", 0))
	var slots := a.equip_slots()
	for i in slots.size():
		if int(slots[i]) == etype:
			a.equips[i] = eq
			return


func _mean(arr: Array) -> float:
	var s := 0.0
	for v in arr:
		s += float(v)
	return s / maxf(1.0, float(arr.size()))


func _median(arr: Array) -> float:
	if arr.is_empty():
		return 0.0
	var a := arr.duplicate()
	a.sort()
	var n := a.size()
	return float(a[n / 2]) if n % 2 == 1 else (float(a[n / 2 - 1]) + float(a[n / 2])) * 0.5


func _stddev(arr: Array) -> float:
	if arr.is_empty():
		return 0.0
	var m := _mean(arr)
	var acc := 0.0
	for v in arr:
		var d := float(v) - m
		acc += d * d
	return sqrt(acc / float(arr.size()))


func _round4(v: float) -> float:
	return snappedf(v, 0.0001)


func _round2(v: float) -> float:
	return snappedf(v, 0.01)


func _run_one(cfg: Dictionary) -> Dictionary:
	var aid := int(cfg.aid)
	var troop_id := int(cfg.troop)
	var honghuang := bool(cfg.get("honghuang", false))
	var lv := int(cfg.lv)
	var mastery := int(cfg.mastery)
	var high_diff := bool(cfg.get("high_diff", false))
	var real_mp := bool(cfg.get("real_mp", false))
	var real_hp := bool(cfg.get("real_hp", false))
	var policy := str(cfg.get("policy", "smart_ai"))
	var yomi_on := bool(cfg.get("yomi_on", true))
	var raven_on := bool(cfg.get("raven_on", true))

	XYomiJingliu.NO_COUNTER_T775 = yomi_on
	XRaven.MP_TUNE_T775 = raven_on
	XRaven.clear_cache()

	var r5_list := []
	var r10_list := []
	var basic_list := []
	var actions_list := []
	var counters_list := []
	var reflects_list := []
	var death_turn_list := []
	var min_mp_rate_list := []
	var skill_counts_per_seed := []
	var diag := {}

	for sd in SEEDS:
		var raw_seed := 1000003 + aid * 7919 + int(sd)
		seed(raw_seed)
		var s := XState.new_game_blank()
		s.actor_max_level = 99
		s.random_master = XRandomStream.hex64(raw_seed)
		s.set_switch(2494, true)
		if honghuang:
			s.set_switch(2483, true)
		s.set_variable(20, 30)
		s.set_variable(8, maxi(mastery, 20))
		XState.current = s

		if aid == XRaven.ACTOR:
			s.actor_advance[XRaven.ACTOR] = 5
			s.raven["soul"] = 150000.0
		elif aid == XYomiJingliu.YOMI:
			s.actor_advance[XYomiJingliu.YOMI] = 2

		s.add_actor(aid)
		for i in 5:
			s.set_battle_slot(i, aid if i == 0 else 0)
		var a: XActor = s.actor(aid)
		a.change_level(lv)
		if aid == XRaven.ACTOR:
			XRaven.sync(a)
		elif aid == XYomiJingliu.YOMI:
			for ysid in YOMI_SKILLS:
				a.learn_skill(ysid)
		if high_diff:
			var leader := s.actor(1)
			for hsid in HIGH_DIFF_SKILLS:
				leader.learn_skill(hsid)
				a.learn_skill(hsid)

		for slot_i in a.equips.size():
			a.equips[slot_i] = null
		var art_id := int(cfg.get("art_id", 0))
		if art_id > 0:
			var art: Dictionary = a.make_equip("armor", art_id)
			art["level"] = int(cfg.get("art_lv", 99))
			_equip_in_slot(a, art)
		var wpn_id := int(cfg.get("wpn_id", 0))
		if wpn_id > 0:
			a.equips[0] = a.make_equip("weapon", wpn_id)

		a.param_mark_dirty()
		a.refresh_passive()
		for sid in a.skill_ids:
			if aid == XRaven.ACTOR:
				XSkillMastery.set_level(a, sid, mini(mastery, XSkillMastery.max_level(sid)))
			else:
				a.mastery_levels[sid] = mastery
		a.recover_all()

		var logic := XBattleLogic.new()
		var rng := XBattleRandom.create(str(s.random_master))
		logic.setup(troop_id, s, rng)
		var foe: XEnemy = logic.enemies[0]
		foe.param_refresh()
		foe.hp = foe.mhp
		var orig_mhp := foe.mhp
		if int(sd) == 1:
			diag = {
				"mcr": a.mcr,
				"reduce_10126": XBattleLogic.consume_reduce(a, XDB.rec("Skills", 10126)) if aid == XRaven.ACTOR else 0.0,
				"eff_m_10126": XSkillMastery.effective(a, 10126, true) if aid == XRaven.ACTOR else 0,
				"cost_10126": int(logic.skill_cost(a, XDB.rec("Skills", 10126)).mp) if aid == XRaven.ACTOR else 0,
				"cost_10127": int(logic.skill_cost(a, XDB.rec("Skills", 10127)).mp) if aid == XRaven.ACTOR else 0,
				"mmp": a.mmp,
				"actor_states": a.state_ids.duplicate(),
				"foe_states": foe.state_ids.duplicate(),
				"has_8110": a.skill_ids.has(8110),
			}

		var total_dmg := 0.0
		var dmg5 := 0.0
		var basic_cnt := 0
		var act_cnt := 0
		var cnt_hits := 0
		var ref_hits := 0
		var death_turn := 0
		var min_mp_rate := 1.0
		var scounts := {}

		for t in 10:
			logic.start_turn()
			var n_act := 1
			for p in a.action_plus_set():
				if rng.rule_now().next_float("action_plus") < float(p):
					n_act += 1
			for _k in n_act:
				if a.is_dead() or not logic.can_move(a):
					continue
				if not real_mp:
					a.mp = a.mmp
					a.tp = 100.0
				if not real_hp:
					a.hp = a.mhp
				var sk = null
				if policy == "kuangdao_d306":
					for cand in KUANGDAO_PRIORITY:
						if a.skill_ids.has(cand) and logic.can_use(a, XDB.rec("Skills", cand)):
							sk = XDB.rec("Skills", cand)
							break
				elif policy == "raven_wrong_10125_first":
					for cand in RAVEN_WRONG_PRIORITY:
						if cand == 10127 and XRaven.myth_turns(a) > 0:
							continue
						if a.skill_ids.has(cand) and logic.can_use(a, XDB.rec("Skills", cand)):
							sk = XDB.rec("Skills", cand)
							break
					if sk == null:
						sk = XDB.rec("Skills", 1)
				if sk == null:
					var pick := XSmartAI.choose(logic, a)
					sk = pick.get("skill")
				if sk == null:
					sk = XDB.rec("Skills", 1)
				var chosen_id := int(sk.get("id", 1))
				act_cnt += 1
				if chosen_id == 1:
					basic_cnt += 1
				scounts[str(chosen_id)] = int(scounts.get(str(chosen_id), 0)) + 1

				var logs: Array = logic.act(a, sk, foe)
				for e in logs:
					if e is Dictionary:
						var typ := str(e.get("type", ""))
						if typ == "hit" and is_same(e.get("target"), foe):
							total_dmg += maxf(0.0, float(e.get("hp", 0.0)))
						elif typ == "regen" and e.has("raven") and is_same(e.get("target"), foe):
							total_dmg += maxf(0.0, float(e.get("hp", 0.0)))
						elif typ == "counter":
							cnt_hits += 1
						elif typ == "reflect":
							ref_hits += 1
				min_mp_rate = minf(min_mp_rate, a.mp / maxf(1.0, a.mmp))
				if a.is_dead() and death_turn == 0:
					death_turn = t + 1
				if foe.is_dead():
					foe.remove_state(1)
				foe.hp = orig_mhp
			logic.end_turn()
			if t == 4:
				dmg5 = total_dmg

		r5_list.append(dmg5 / 1.0e12)
		r10_list.append(total_dmg / 1.0e12)
		basic_list.append(basic_cnt)
		actions_list.append(act_cnt)
		counters_list.append(cnt_hits)
		reflects_list.append(ref_hits)
		death_turn_list.append(death_turn)
		min_mp_rate_list.append(_round4(min_mp_rate))
		skill_counts_per_seed.append(scounts)

		if aid == XRaven.ACTOR:
			XRaven.end_battle(s)
		elif aid == XYomiJingliu.YOMI:
			XYomiJingliu.end_battle()
		logic.end_battle(0)

	return {
		"tag": str(cfg.tag),
		"aid": aid,
		"troop": troop_id,
		"honghuang": honghuang,
		"lv": lv,
		"mastery": mastery,
		"high_diff": high_diff,
		"real_mp": real_mp,
		"real_hp": real_hp,
		"policy": policy,
		"art_id": int(cfg.get("art_id", 0)),
		"art_lv": int(cfg.get("art_lv", 99)),
		"wpn_id": int(cfg.get("wpn_id", 0)),
		"yomi_on": yomi_on,
		"raven_on": raven_on,
		"r5_T": r5_list.map(_round4),
		"r10_T": r10_list.map(_round4),
		"r10_T_2dp": r10_list.map(_round2),
		"r5_mean_T": _round4(_mean(r5_list)),
		"r5_med_T": _round4(_median(r5_list)),
		"r10_mean_T": _round4(_mean(r10_list)),
		"r10_med_T": _round4(_median(r10_list)),
		"r10_min_T": _round4(r10_list.min()),
		"r10_max_T": _round4(r10_list.max()),
		"r10_std_T": _round4(_stddev(r10_list)),
		"basic_attacks": basic_list,
		"total_actions": actions_list,
		"counters": counters_list,
		"reflects": reflects_list,
		"death_turn": death_turn_list,
		"min_mp_rate": min_mp_rate_list,
		"skills_by_seed": skill_counts_per_seed,
		"diag": diag,
	}


func _attach_ratios(row: Dictionary, base: Dictionary) -> void:
	var b10_mean := float(base.r10_mean_T)
	var b5_med := float(base.r5_med_T)
	var b10_med := float(base.r10_med_T)
	row["base_tag"] = str(base.tag)
	row["ratio_10r_mean"] = _round4(float(row.r10_mean_T) / b10_mean) if b10_mean > 0.0 else null
	var r5m := float(row.r5_med_T) / b5_med if b5_med > 0.0 else -1.0
	var r10m := float(row.r10_med_T) / b10_med if b10_med > 0.0 else -1.0
	row["ratio_5r_med"] = _round4(r5m) if r5m >= 0.0 else null
	row["ratio_10r_med"] = _round4(r10m) if r10m >= 0.0 else null
	row["b_med"] = _round4((r5m + r10m) * 0.5) if (r5m >= 0.0 and r10m >= 0.0) else null


func _run() -> void:
	TestEnv.isolate("t775_bench", false)
	var out_path := ""
	var uargs := OS.get_cmdline_user_args()
	for i in uargs.size():
		if uargs[i] == "--out" and i + 1 < uargs.size():
			out_path = uargs[i + 1]

	XTestMode.set_enabled(false)
	var prev_ra := XRiftAlien.ENABLED
	var prev_mw := XMagicWeapon.SCALE_99_TO_888
	var prev_yomi := XYomiJingliu.NO_COUNTER_T775
	var prev_raven := XRaven.MP_TUNE_T775
	XRiftAlien.ENABLED = false
	XMagicWeapon.SCALE_99_TO_888 = true

	var specs := [
		# ---- 狂刀基准 ----
		{"tag": "kd_466_lv80_m32", "aid": 122, "troop": 466, "honghuang": false, "lv": 80, "mastery": 32, "art_id": 4575, "wpn_id": 2019, "policy": "kuangdao_d306"},
		{"tag": "kd_466_lv99_m32", "aid": 122, "troop": 466, "honghuang": false, "lv": 99, "mastery": 32, "art_id": 4575, "wpn_id": 2019, "policy": "kuangdao_d306"},
		{"tag": "kd_854_lv80_m32", "aid": 122, "troop": 854, "honghuang": true, "lv": 80, "mastery": 32, "art_id": 4575, "wpn_id": 2019, "policy": "kuangdao_d306"},
		{"tag": "kd_854_lv99_m32", "aid": 122, "troop": 854, "honghuang": true, "lv": 99, "mastery": 32, "art_id": 4575, "wpn_id": 2019, "policy": "kuangdao_d306"},
		{"tag": "kd_468_lv80_m32", "aid": 122, "troop": 468, "honghuang": false, "lv": 80, "mastery": 32, "art_id": 4575, "wpn_id": 2019, "policy": "kuangdao_d306"},
		{"tag": "kd_466_lv80_x4_m8", "aid": 122, "troop": 466, "honghuang": false, "lv": 80, "mastery": 8, "high_diff": true, "real_mp": true, "art_id": 4575, "wpn_id": 2019, "policy": "kuangdao_d306"},
		{"tag": "kd_466_lv99_x4_m8", "aid": 122, "troop": 466, "honghuang": false, "lv": 99, "mastery": 8, "high_diff": true, "real_mp": true, "art_id": 4575, "wpn_id": 2019, "policy": "kuangdao_d306"},
		{"tag": "kd_854_lv80_x4_m8", "aid": 122, "troop": 854, "honghuang": true, "lv": 80, "mastery": 8, "high_diff": true, "real_mp": true, "art_id": 4575, "wpn_id": 2019, "policy": "kuangdao_d306"},
		{"tag": "kd_854_lv99_x4_m8", "aid": 122, "troop": 854, "honghuang": true, "lv": 99, "mastery": 8, "high_diff": true, "real_mp": true, "art_id": 4575, "wpn_id": 2019, "policy": "kuangdao_d306"},
		{"tag": "kd_468_lv80_x4_m8", "aid": 122, "troop": 468, "honghuang": false, "lv": 80, "mastery": 8, "high_diff": true, "real_mp": true, "art_id": 4575, "wpn_id": 2019, "policy": "kuangdao_d306"},

		# ---- 黄泉 Y1（实血 m32，改前 vs 改后）----
		{"tag": "yomi_off_466_lv80", "base": "kd_466_lv80_m32", "aid": 169, "troop": 466, "honghuang": false, "lv": 80, "mastery": 32, "real_hp": true, "art_id": 4578, "wpn_id": 1559, "yomi_on": false},
		{"tag": "yomi_on_466_lv80", "base": "kd_466_lv80_m32", "aid": 169, "troop": 466, "honghuang": false, "lv": 80, "mastery": 32, "real_hp": true, "art_id": 4578, "wpn_id": 1559, "yomi_on": true},
		{"tag": "yomi_off_466_lv99", "base": "kd_466_lv99_m32", "aid": 169, "troop": 466, "honghuang": false, "lv": 99, "mastery": 32, "real_hp": true, "art_id": 4578, "wpn_id": 1559, "yomi_on": false},
		{"tag": "yomi_on_466_lv99", "base": "kd_466_lv99_m32", "aid": 169, "troop": 466, "honghuang": false, "lv": 99, "mastery": 32, "real_hp": true, "art_id": 4578, "wpn_id": 1559, "yomi_on": true},
		{"tag": "yomi_off_854_lv80", "base": "kd_854_lv80_m32", "aid": 169, "troop": 854, "honghuang": true, "lv": 80, "mastery": 32, "real_hp": true, "art_id": 4578, "wpn_id": 1559, "yomi_on": false},
		{"tag": "yomi_on_854_lv80", "base": "kd_854_lv80_m32", "aid": 169, "troop": 854, "honghuang": true, "lv": 80, "mastery": 32, "real_hp": true, "art_id": 4578, "wpn_id": 1559, "yomi_on": true},
		{"tag": "yomi_off_854_lv99", "base": "kd_854_lv99_m32", "aid": 169, "troop": 854, "honghuang": true, "lv": 99, "mastery": 32, "real_hp": true, "art_id": 4578, "wpn_id": 1559, "yomi_on": false},
		{"tag": "yomi_on_854_lv99", "base": "kd_854_lv99_m32", "aid": 169, "troop": 854, "honghuang": true, "lv": 99, "mastery": 32, "real_hp": true, "art_id": 4578, "wpn_id": 1559, "yomi_on": true},
		{"tag": "yomi_off_468_lv80", "base": "kd_468_lv80_m32", "aid": 169, "troop": 468, "honghuang": false, "lv": 80, "mastery": 32, "real_hp": true, "art_id": 4578, "wpn_id": 1559, "yomi_on": false},
		{"tag": "yomi_on_468_lv80", "base": "kd_468_lv80_m32", "aid": 169, "troop": 468, "honghuang": false, "lv": 80, "mastery": 32, "real_hp": true, "art_id": 4578, "wpn_id": 1559, "yomi_on": true},

		# ---- 渡鸦 R2 满蓝锚点（m32，XSmartAI，验证改前 === 改后）----
		{"tag": "raven_off_466_lv80_full", "base": "kd_466_lv80_m32", "aid": 167, "troop": 466, "honghuang": false, "lv": 80, "mastery": 32, "art_id": 4001, "wpn_id": 1616, "raven_on": false},
		{"tag": "raven_on_466_lv80_full", "base": "kd_466_lv80_m32", "aid": 167, "troop": 466, "honghuang": false, "lv": 80, "mastery": 32, "art_id": 4001, "wpn_id": 1616, "raven_on": true},
		{"tag": "raven_off_466_lv99_full", "base": "kd_466_lv99_m32", "aid": 167, "troop": 466, "honghuang": false, "lv": 99, "mastery": 32, "art_id": 4001, "wpn_id": 1616, "raven_on": false},
		{"tag": "raven_on_466_lv99_full", "base": "kd_466_lv99_m32", "aid": 167, "troop": 466, "honghuang": false, "lv": 99, "mastery": 32, "art_id": 4001, "wpn_id": 1616, "raven_on": true},
		{"tag": "raven_off_854_lv80_full", "base": "kd_854_lv80_m32", "aid": 167, "troop": 854, "honghuang": true, "lv": 80, "mastery": 32, "art_id": 4001, "wpn_id": 1616, "raven_on": false},
		{"tag": "raven_on_854_lv80_full", "base": "kd_854_lv80_m32", "aid": 167, "troop": 854, "honghuang": true, "lv": 80, "mastery": 32, "art_id": 4001, "wpn_id": 1616, "raven_on": true},
		{"tag": "raven_off_854_lv99_full", "base": "kd_854_lv99_m32", "aid": 167, "troop": 854, "honghuang": true, "lv": 99, "mastery": 32, "art_id": 4001, "wpn_id": 1616, "raven_on": false},
		{"tag": "raven_on_854_lv99_full", "base": "kd_854_lv99_m32", "aid": 167, "troop": 854, "honghuang": true, "lv": 99, "mastery": 32, "art_id": 4001, "wpn_id": 1616, "raven_on": true},

		# ---- 渡鸦 R2 高难 ×4 实蓝（m8，XSmartAI，改前 vs 改后）----
		{"tag": "raven_off_466_lv80_x4", "base": "kd_466_lv80_x4_m8", "aid": 167, "troop": 466, "honghuang": false, "lv": 80, "mastery": 8, "high_diff": true, "real_mp": true, "art_id": 4001, "wpn_id": 1616, "raven_on": false},
		{"tag": "raven_on_466_lv80_x4", "base": "kd_466_lv80_x4_m8", "aid": 167, "troop": 466, "honghuang": false, "lv": 80, "mastery": 8, "high_diff": true, "real_mp": true, "art_id": 4001, "wpn_id": 1616, "raven_on": true},
		{"tag": "raven_off_466_lv99_x4", "base": "kd_466_lv99_x4_m8", "aid": 167, "troop": 466, "honghuang": false, "lv": 99, "mastery": 8, "high_diff": true, "real_mp": true, "art_id": 4001, "wpn_id": 1616, "raven_on": false},
		{"tag": "raven_on_466_lv99_x4", "base": "kd_466_lv99_x4_m8", "aid": 167, "troop": 466, "honghuang": false, "lv": 99, "mastery": 8, "high_diff": true, "real_mp": true, "art_id": 4001, "wpn_id": 1616, "raven_on": true},
		{"tag": "raven_off_854_lv80_x4", "base": "kd_854_lv80_x4_m8", "aid": 167, "troop": 854, "honghuang": true, "lv": 80, "mastery": 8, "high_diff": true, "real_mp": true, "art_id": 4001, "wpn_id": 1616, "raven_on": false},
		{"tag": "raven_on_854_lv80_x4", "base": "kd_854_lv80_x4_m8", "aid": 167, "troop": 854, "honghuang": true, "lv": 80, "mastery": 8, "high_diff": true, "real_mp": true, "art_id": 4001, "wpn_id": 1616, "raven_on": true},
		{"tag": "raven_off_854_lv99_x4", "base": "kd_854_lv99_x4_m8", "aid": 167, "troop": 854, "honghuang": true, "lv": 99, "mastery": 8, "high_diff": true, "real_mp": true, "art_id": 4001, "wpn_id": 1616, "raven_on": false},
		{"tag": "raven_on_854_lv99_x4", "base": "kd_854_lv99_x4_m8", "aid": 167, "troop": 854, "honghuang": true, "lv": 99, "mastery": 8, "high_diff": true, "real_mp": true, "art_id": 4001, "wpn_id": 1616, "raven_on": true},
		{"tag": "raven_off_468_lv80_x4", "base": "kd_468_lv80_x4_m8", "aid": 167, "troop": 468, "honghuang": false, "lv": 80, "mastery": 8, "high_diff": true, "real_mp": true, "art_id": 4001, "wpn_id": 1616, "raven_on": false},
		{"tag": "raven_on_468_lv80_x4", "base": "kd_468_lv80_x4_m8", "aid": 167, "troop": 468, "honghuang": false, "lv": 80, "mastery": 8, "high_diff": true, "real_mp": true, "art_id": 4001, "wpn_id": 1616, "raven_on": true},

		# ---- 消融对照：同装同种子把 10125 误排在 10126 前（复现 v0.1 0.01x 夹具误差）----
		{"tag": "raven_ablation_10125first_466_lv80", "base": "kd_466_lv80_m32", "aid": 167, "troop": 466, "honghuang": false, "lv": 80, "mastery": 32, "art_id": 4001, "wpn_id": 1616, "raven_on": true, "policy": "raven_wrong_10125_first"},
		{"tag": "raven_ablation_10125first_854_lv80", "base": "kd_854_lv80_m32", "aid": 167, "troop": 854, "honghuang": true, "lv": 80, "mastery": 32, "art_id": 4001, "wpn_id": 1616, "raven_on": true, "policy": "raven_wrong_10125_first"},
	]

	var rows := []
	var by_tag := {}
	for sp in specs:
		var r := _run_one(sp)
		if sp.has("base"):
			_attach_ratios(r, by_tag[str(sp.base)])
		by_tag[str(sp.tag)] = r
		rows.append(r)
		print("T775_BENCH ", JSON.stringify({
			"tag": r.tag,
			"r5_T": r.r5_T,
			"r10_T": r.r10_T,
			"r10_mean_T": r.r10_mean_T,
			"r10_med_T": r.r10_med_T,
			"r10_std_T": r.r10_std_T,
			"ratio_10r_mean": r.get("ratio_10r_mean"),
			"b_med": r.get("b_med"),
			"basic_attacks": r.basic_attacks,
			"total_actions": r.total_actions,
			"counters": r.counters,
			"death_turn": r.death_turn,
		}))

	var report := {
		"task": "T775_R1",
		"fixture": {
			"mode": "xiyou",
			"test_mode": false,
			"rift_alien_enabled": false,
			"scale_99_to_888": true,
			"seeds": SEEDS,
			"seed_formula": "1000003 + aid * 7919 + seed",
			"excluded_seeds": [],
			"switches": {"2494": true, "2483_honghuang": true},
			"variables": {"20": 30, "8": "max(mastery, 20) (32 for m32, 20 for m8)"},
			"high_diff_skills": {"ids": HIGH_DIFF_SKILLS, "learned_on": "actor(1) + subject (for sync_difficulty_on_battle >=167)"},
			"turns": 10,
			"enemy_hp_reset_after_action": "orig_mhp",
			"kuangdao": {"aid": 122, "art": 4575, "art_lv": 99, "wpn": 2019, "policy": "kuangdao_d306 [6039,6028,6026,6025,6024,6023,6022,6021] -> XSmartAI.choose"},
			"yomi": {"aid": 169, "advance": 2, "art": 4578, "art_lv": 99, "wpn": 1559, "policy": "XSmartAI.choose", "real_hp": true},
			"raven": {"aid": 167, "advance": 5, "soul": 150000, "art": 4001, "art_lv": 99, "wpn": 1616, "policy": "XSmartAI.choose (ablation: [10127,10125,10126,10124,10123,10122])"},
			"ratio_definitions": {
				"ratio_10r_mean": "mean(subject_10r_3seeds) / mean(kuangdao_10r_3seeds)",
				"b_med": "(median(subject_5r) / median(kuangdao_5r) + median(subject_10r) / median(kuangdao_10r)) / 2"
			},
			"oom_definition": "chosen skill id == 1 (basic attack) count per seed across 10 turns; total_actions also recorded",
		},
		"rows": rows,
	}

	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(report, "  ") + "\n")
			f.close()
			print("T775_BENCH_SAVED ", out_path)
		else:
			push_error("Failed to open output path: " + out_path)

	XRiftAlien.ENABLED = prev_ra
	XMagicWeapon.SCALE_99_TO_888 = prev_mw
	XYomiJingliu.NO_COUNTER_T775 = prev_yomi
	XRaven.MP_TUNE_T775 = prev_raven
	XRaven.clear_cache()
	XState.current = null
	get_tree().quit.call_deferred(0)
