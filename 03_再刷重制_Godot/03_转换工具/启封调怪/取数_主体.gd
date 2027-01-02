extends RefCounted
## 取数主体：由 取数.gd 在自动加载就绪后再载入。只读：在启封档状态下调游戏自己的函数开战，把实际生效的数写成 JSON，不写任何游戏数据。
## 输入 JSON：{mode: "dump"|"team", jobs: [...], bases: {K: 基准线}, difficulty: {Q, R}, cross_check}
## - dump：每个 job（敌群×地图×层×开法）五档各真开一场（XBattleLogic.setup），记每只敌人的现值、敌群页里的变身／回满／出现／强制；
##   给了 bases（基准线）就顺带用 XTianqiEnemyLine（E1 生成器）解目标值，仍然一个敌人数值都不改。
## - team：给试算用的参考队（丙档中位装备一支队），读四人逐人能力值。

const KIT := "res://tests/lib/tq_save_kit.gd"
const DIFFS := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]
const P := ["mhp", "mmp", "atk", "def", "mat", "mdf", "agi", "luk"]

var cfg := {}
var out := {"rows": [], "errors": [], "stamp": {}}


func run(in_path: String, out_path: String) -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string(in_path))
	var kit = load(KIT).new("t612_dump")
	XTianqiSegAlien.ENABLED = false  # 五档用同一把尺：关掉按层段随机异化（异化规则另记）
	out.stamp = {"base_damage": XTianqiCombat.combat_rule("base_damage"), "enemy_hp_pct": XTianqiCombat.combat_rule("enemy_hp_pct"),
		"line_enabled_default": XTianqiEnemyLine.ENABLED}
	if str(cfg.mode) == "team":
		_teams()
	else:
		for key in cfg.get("diffs", DIFFS):  # T879：可以只取一部分难度（调怪表.py 一档一份，断了接着跑）
			_dump(key)
			print("STEP ", key)
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	kit.teardown()
	print("DUMP_OK")


# ---------------- 开一场 ----------------

func _prepare(job: Dictionary, st: XState, key: String) -> bool:
	var sp: Dictionary = job.get("special", {})
	match str(sp.get("kind", "")):
		"hongjun":
			return XTianqiSummit.prepare_hongjun(st)
		"horsemen":
			st.flags.tianqi["line"] = str(sp.line)
			XTianqiLine.progress(str(sp.line), st)["stage"] = XTianqiLine.stage_done(str(sp.line))
			return XTianqiHorsemen.prepare(str(sp.line), st, str(sp.mode))
		"qiyin":
			return XTianqiQiyinRule.prepare(str(sp.seal), bool(sp.boss), {})
		"dragon":
			XTianqiQiyinDragonRun.prepare(key)
			return true
		"gojo":
			# 试炼只在五条悟出战时换成影子：让他入队、按进阶等级上场（影子的血跟着他的等级本体算）
			if not st.party.has(180):
				XTianqi._joining = true
				st.add_actor(180)
				XTianqi._joining = false
			st.actor_max_level = int(job.level)
			st.actor(180).change_level_mv(int(job.level))
			st.party.assign([180])  # 和 XTianqiGojoTrial.begin 一样换成单挑
			st.battle_slots = [180, 0, 0, 0, 0]
			XTianqiGojoTrial.prepare(int(sp.tier))
			return st.battle_members().any(func(a): return int(a.actor_id) == 180)
		"cat":  # 照 XCat.start_trial 换成单挑
			XTianqi._joining = true
			st.add_actor(XCat.ACTOR)
			XTianqi._joining = false
			st.actor_max_level = int(job.level)
			st.actor(XCat.ACTOR).change_level_mv(int(job.level))
			st.flags["_codexCatTrial"] = {"actors": st.party.duplicate(), "slots": st.battle_slots.duplicate()}
			st.party.assign([XCat.ACTOR])
			st.battle_slots = [XCat.ACTOR, 0, 0, 0, 0]
			return true
		"preset":
			st.flags.tianqi["line"] = str(sp.line)
			var mod = {"war": XTianqiWarAlien, "famine": XTianqiFamineAlien, "plague": XTianqiPlagueAlien, "death": XTianqiDeathAlien}[str(sp.line)]
			return mod.prepare(str(sp.key), st)
		"xinmo":
			var ref := XZhenqi.trial_ref(st, 1)
			XZhenqi.pending_trial = {"actorId": int(st.battle_members()[0].actor_id), "target": int(sp.get("target", 1)), "ref": ref, "kind": "心魔", "troopId": int(job.troop), "brand": true}
			return true
		"shenbing":
			var ref2 := XZhenqi.trial_ref(st, 1)
			ref2.scale = XZhenqi.WEAPON_TRIAL_SCALE
			XZhenqi.pending_scale = {"ref": ref2, "master": 0, "wtype": 0, "troopId": int(job.troop)}
			return true
	return true


func _enemy(e: XEnemy, i: int) -> Dictionary:
	var r := {"i": i, "id": int(e.enemy_id), "name": str(e.data().get("name", "")), "hidden": bool(e.hidden), "hp": e.mhp,
		"out": e.output_scale, "focus": [e.focus_skill, e.focus_scale], "boss": bool(e.boss_difficulty_boss),
		"harm": e._passive_cache.get("harmRe", {}).duplicate() if e._passive_cache is Dictionary else {},
		"harm_pct": float(e._passive_cache.get("globalHarmRi", 0.0)) if e._passive_cache is Dictionary else 0.0,
		"hrg": e.xparam(7), "eva": e.xparam(1), "mev": e.xparam(4), "tier": XTianqiEnemyLine.tier_of_name(str(e.data().get("name", "")), XTianqiCombat.boss_or(e, XEnemy.boss_id(e.enemy_id))),
		"cls": XTianqiSegAlien.class_of(e), "rec": str(e.horseman.get("rec", {}).get("_ref", "")) if not e.horseman.is_empty() else "",
		"horseman": not e.horseman.is_empty(), "actions": e.data().get("actions", []).map(func(a): return int(a.get("skillId", 0)))}
	for p in range(2, 8):
		r[P[p]] = roundi(e.param(p))
	return r


## 敌群页里和血量、阵容有关的指令（公共事件跟两层；领域关着时照游戏只留 334）
func _scan(list: Array, depth: int, acc: Array) -> void:
	for c in list:
		var p: Array = c.get("parameters", [])
		match int(c.get("code", 0)):
			117:
				if depth < 2:
					var ce: Array = XDB.rec("CommonEvents", int(p[0])).get("list", [])
					if XGuardianRework.DOMAIN_OFF and int(p[0]) in XGuardianRework.DOMAIN_EVENTS:
						ce = ce.filter(func(x): return int(x.get("code", 0)) == 334)
					_scan(ce, depth + 1, acc)
			331, 334, 335, 336, 339, 340:
				acc.append([int(c.code), p.map(func(x): return x if (x is int or x is float or x is bool) else str(x))])


func _pages(troop: int) -> Array:
	var res := []
	for pg in XDB.rec("Troops", troop).get("pages", []):
		var acc := []
		_scan(pg.get("list", []), 0, acc)
		if acc.is_empty():
			continue
		var c: Dictionary = pg.conditions
		res.append({"span": int(pg.get("span", 0)), "turn": [int(c.get("turnA", 0)), int(c.get("turnB", 0))] if bool(c.get("turnValid", false)) else null,
			"hp": [int(c.get("enemyIndex", 0)), int(c.get("enemyHp", 0))] if bool(c.get("enemyValid", false)) else null,
			"sw": int(c.get("switchId", 0)) if bool(c.get("switchValid", false)) else 0, "cmds": acc})
	return res


func _dump(key: String) -> void:
	# 普通场只留一个上阵的弱者（敌人的数和人数无关，交付单里拿五人队整份对过），开一场快得多；
	# 特殊玩法（骑士的敏捷跟队伍走、心魔要读上阵的人）照五人队开；五条悟、小猫会入队，每次单开一份新档，别带进后面的场次。
	var full: XState = load(KIT).new_game(key)
	var solo: XState = load(KIT).new_game(key)
	var keep := int(solo.battle_members()[0].actor_id)
	for id in solo.party.duplicate():
		if int(id) != keep:
			solo.remove_actor(int(id))
	for job in cfg.jobs:
		if job.get("diffs") is Array and not key in job.diffs:
			continue
		var kind := str(job.get("special", {}).get("kind", ""))
		var st: XState = load(KIT).new_game(key) if kind in ["gojo", "cat"] else full if kind != "" or bool(cfg.get("full_party", false)) else solo
		XState.current = st
		st.map_id = int(job.map)
		st.set_variable(20, int(job.prog))
		var ok := _prepare(job, st, key)
		if not ok:
			out.errors.append([key, job.key, "这种开法没被收（prepare 返回 false）"])
			continue
		var logic := XBattleLogic.new()
		logic.setup(int(job.troop), st)
		var row := {"key": job.key, "diff": key, "enemies": [], "transforms": [], "guard": XGuardianRework.troop_floor(logic)}
		for i in logic.enemies.size():
			row.enemies.append(_enemy(logic.enemies[i], i))
		if key == "xunchang" or not (out.get("pages", {}) as Dictionary).has(job.key):
			if not out.has("pages"):
				out["pages"] = {}
			out.pages[job.key] = _pages(int(job.troop))
		# 按哪层算：出表工具和游戏里的生成器各算一遍，必须一样。骑士、五条悟、七首之龙不进线；小明 75 级那场要本人在队才认得出，不对
		if job.has("calc_floor") and not str(job.kind) in ["天启骑士", "五条悟试炼", "七首之龙", "木桩"] and str(job.key) != "B824@75":
			var fi: Dictionary = XTianqiEnemyLine.floor_info(logic, st)
			if int(fi.floor) != int(job.calc_floor) or (str(fi.excluded) != "") != job.has("excluded"):
				out.errors.append([key, job.key, "按哪层算对不上：生成器 %d（%s），出表 %d" % [int(fi.floor), str(fi.src), int(job.calc_floor)]])
		for k in cfg.get("bases", {}):  # {候选 K: 基准线}：同一场只开一次，几个 K 一起解
			if not row.has("target"):
				row["target"] = {}
			row.target[k] = _target(logic, st, job, key, cfg.bases[k], k == cfg.bases.keys()[0])
		for pg in _pages(int(job.troop)):
			for c in pg.cmds:
				if int(c[0]) == 336:
					var idx := int(c[1][0])
					if idx < 0 or idx >= logic.enemies.size():
						continue
					var frac: float = (float(pg.hp[1]) / 100.0) if pg.hp is Array else 1.0
					logic.enemy_transform(idx, int(c[1][1]))
					var er := _enemy(logic.enemies[idx], idx)
					er["at"] = frac
					row.transforms.append(er)
		out.rows.append(row)
		XZhenqi.battle = {}


# ---------------- 目标值（E1 生成器，只算不改） ----------------

## 和 XTianqiEnemyLine.shadow_report 同一套静态函数；多两样：层、档位可以由 job 指定（七印、心魔、深渊、没有层号的地图），五档都出。
func _target(logic, st: XState, job: Dictionary, key: String, base_line: Dictionary, check: bool) -> Dictionary:
	var EL = XTianqiEnemyLine
	var t: Dictionary = EL.table()
	EL.BASE_OVERRIDE = base_line
	var old_ov: Dictionary = t.difficulty.get("floor_overrides", {}).duplicate(true)
	for col in ["Q", "R"]:
		for d in cfg.difficulty[col]:
			t.difficulty[col][d] = cfg.difficulty[col][d]
	t.difficulty["floor_overrides"] = cfg.difficulty.get("floor_overrides", {})
	var f := int(job.floor)
	var res := {"floor": f, "enemies": [], "groups": [], "pending": []}
	var base: Dictionary = EL.base_of(f, key)
	var base_j: Dictionary = EL.base_of(f, "jianxian")
	var q: int = EL.coef("Q", key, f)
	var r: int = EL.coef("R", key, f)
	var n: int = EL.n_of(key)
	if base.is_empty() or base_j.is_empty() or q < 0 or r < 0:
		res.pending.append({"idx": -1, "what": "这一层没有基准线或难度系数"})
		return res
	var rows := []
	var force: Dictionary = job.get("tier", {})
	for i in logic.enemies.size():
		var e: XEnemy = logic.enemies[i]
		var td: Dictionary = EL.tier_of_name(str(e.data().get("name", "")), XTianqiCombat.boss_or(e, XEnemy.boss_id(e.enemy_id)))
		var tier := str(td.tier)
		if force.has(str(i)):
			tier = str(force[str(i)])
		elif force.has("*"):
			tier = str(force["*"])
		var old := {}
		for p in 8:
			old[P[p]] = roundi(e.param(p))
		rows.append({"idx": i, "id": e.enemy_id, "name": str(e.data().get("name", "")), "hidden": e.hidden, "tier": tier, "mods": td.mods, "old": old, "new": null, "flags": td.flags.duplicate()})
	var strong := int(cfg.get("strong", {}).get(key, 0))  # 这一档的基准队带几个超强者
	var rows2 := rows.duplicate(true)
	var u: float = EL.unit_out(float(base_j.E), r, EL.w_of(key), n)
	var e_now := float(base_j.E) * float(r) / 100.0
	var groups: Array = EL._make_groups(rows, bool(job.get("guard", false)), key, f, base, float(base_j.H), q, u, res.pending)
	var groups2 := groups.duplicate(true)
	for g in groups:
		EL._solve_group(logic, g, rows, f, key, base, n, res.pending, e_now)
	for row in rows:
		var o := {"i": row.idx, "tier": row.tier, "mods": row.mods, "pool": row.get("pool", null), "out": row.get("out", null), "new": row.new, "flags": row.flags, "phases": row.get("phases", []), "ls_cap": row.get("mhp_if_ls_cap", null), "short": row.get("short", {})}
		if key == "jianxian" and check:
			o["casts"] = row.get("cast_sum", {})
			o["mech"] = row.get("mech", null)
		res.enemies.append(o)
	res.groups = groups.map(func(g): return {"kind": g.kind, "tier": g.tier, "members": g.members, "b_hp": g.b_hp, "b_out": g.b_out})
	res["U"] = u
	# 吃「每个超强者 +20%」的首领：偶数回合霸体，掉血再乘一次同样的倍率（boss_output_context.loss_value，机制伤害也算在内）。
	# 奇偶回合各半，平均多打 (1＋倍率)÷2，所以先把要打的伤害除掉这一乘再解一遍攻击；能力值那一乘留给 调怪表.py 除。
	var boss := range(rows.size()).filter(func(i): return bool(logic.enemies[i].boss_difficulty_boss))
	if strong > 0 and not boss.is_empty():
		var m := 1.0 + 0.2 * strong
		for g in groups2:
			g.b_out = roundi(float(g.b_out) / ((1.0 + m) / 2.0))
			EL._solve_group(logic, g, rows2, f, key, base, n, [], e_now)
		for i in boss:
			res.enemies[i]["strong"] = {"n": strong, "new": rows2[i].new, "flags": rows2[i].flags, "phases": rows2[i].get("phases", []), "ls_cap": rows2[i].get("mhp_if_ls_cap", null), "short": rows2[i].get("short", {})}
	EL.BASE_OVERRIDE = {}
	t.difficulty["floor_overrides"] = old_ov
	if check and bool(cfg.get("cross_check", false)) and force.is_empty() and int(st.map_id) > 0 and not job.has("excluded") and int(EL.floor_info(logic, st).floor) == f:
		_cross(logic, st, job, key, res, base_line)
	return res


## 自检：普通场和 E1 自己的 shadow_report 逐只对，差一个数就记错误；K 只乘在 H 上、解法一样，只拿第一个 K 对
func _cross(logic, st: XState, job: Dictionary, key: String, res: Dictionary, base_line: Dictionary) -> void:
	var EL = XTianqiEnemyLine
	var t: Dictionary = EL.table()
	var old_ov: Dictionary = t.difficulty.get("floor_overrides", {}).duplicate(true)
	t.difficulty["floor_overrides"] = cfg.difficulty.get("floor_overrides", {})
	EL.BASE_OVERRIDE = base_line
	EL.PILOT_ONLY = false
	var rep: Dictionary = EL.shadow_report(logic, st)
	EL.PILOT_ONLY = true
	EL.BASE_OVERRIDE = {}
	t.difficulty["floor_overrides"] = old_ov
	out["cross_n"] = int(out.get("cross_n", 0)) + 1
	for i in rep.enemies.size():
		if str(rep.enemies[i].tier) == "horseman":
			continue
		if JSON.stringify(rep.enemies[i].get("pool")) != JSON.stringify(res.enemies[i].pool) or JSON.stringify(rep.enemies[i].new) != JSON.stringify(res.enemies[i].new):
			out.errors.append([key, job.key, "和 E1 影子报告对不上：第 %d 只" % i])


# ---------------- 试算用参考队 ----------------

func _teams() -> void:
	var CT = load("res://tests/virtual_player/c_tier.gd")
	var BD = load("res://tests/virtual_player/baseline_dps.gd")
	var floors: Array = cfg.floors.map(func(v): return int(v))
	var seeds: Array = cfg.seeds.map(func(v): return int(v))
	for sd in seeds:
		var team: Array = CT.pick_teams(1, sd)[0]
		var gears: Dictionary = CT.floor_gears(team, floors, int(cfg.sets), 10, sd, BD.level_cap)
		for f in floors:
			var s: XState = CT.build_state(team, gears[f], f, BD.level_cap(f), BD.fabao_cap(f), sd, 0.75, true)
			var ms := []
			for a in s.battle_members():
				var tk := float(XTianqiCombat.taken_parts(a, s).get("mult", 1.0))
				var w: Dictionary = CT.K.main_weights(a)
				ms.append({"id": int(a.actor_id), "mhp": a.mhp, "atk": roundi(a.param(2)), "def": roundi(a.param(3)), "mat": roundi(a.param(4)), "mdf": roundi(a.param(5)),
					"agi": roundi(a.param(6)), "luk": roundi(a.param(7)), "eva": roundi(a.xparam(1) * 100.0), "mev": roundi(a.xparam(4) * 100.0), "taken": roundi(tk * 100.0),
					"phys": float(w.get("atk", 0.0)) >= float(w.get("mat", 0.0))})
			out.rows.append({"seed": sd, "floor": f, "level": BD.level_cap(f), "team": ms})
		print("STEP team ", sd)
