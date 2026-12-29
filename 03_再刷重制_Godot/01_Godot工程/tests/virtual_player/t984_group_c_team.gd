extends "res://tests/virtual_player/t867_boss_bench.gd"
## 【小A·T984】全员重量 · 组 C 台子（队友增益与御天光环同种子配对＋批 3B 六人接 t911_weak_boss_bench＋T949 深渊六式 5 人对照＋三敌群攻代表）。
## 改动说明（返修 1）：
## - P1-3：批 3B 六人（9/27/35/39/54/89，迪昂=54）直接复用 t911_weak_boss_bench.gd 的 BenchLogic、28 层九死 B 模板与 t911_policy 固定打法；
##         每件专属必须先证明专属触发次数 > 0 才出倍率，未触发报错（ratio=null, err=b3b_no_trigger），绝不写成 1.000；
## - P2-6：ally 只比另外三人伤害（同种子配对），御天光环由 142 天海麒麟星穿 A134 并验证 4892 生效；
##         abyss6 严格对齐 t949_measure.gd（必中、不暴击、不闪避、不反击、单人上场、自带招排除秘籍/通用书、按各自楼层量 plain/full）。
## 参数：--suite=ally|b3b|abyss6|aoe3（逗号分隔，默认全部） --seed=1 --turns=8 --allow-pre-merge --out=<json>

const PF := preload("res://tests/virtual_player/t984_preflight.gd")
const CT := preload("res://tests/virtual_player/c_tier.gd")
const P3B := preload("res://tests/virtual_player/t911_policy.gd")
const T911B := preload("res://tests/virtual_player/t911_weak_boss_bench.gd")
const T949 := preload("res://tests/virtual_player/t949_measure.gd")

const B3B_ACTORS := [9, 27, 35, 39, 54, 89]
## 每位批 3B 角色的专属实触发战报键（来自 T911B.WORDS），至少触发 1 次才允许出倍率
const B3B_TRIGGER_KEYS := {
	9: ["bear", "crush"],
	27: ["rage"],
	35: ["give", "repay"],
	39: ["counter", "late"],
	54: ["take", "shatter"],
	89: ["song"],
}
const ABYSS6_FIVE := [96, 177, 107, 152, 178]  # 小毒／璇／岩王爷／北凉柿子／粉红妖精
const AOE3_REPS := [108, 168, 169, 170, 171, 172, 174, 179]

var suites := ["ally", "b3b", "abyss6", "aoe3"]
var allow_pre_merge := false
var seed_num := 1
var c_turns := 8


class TeamBench extends Bench:
	var max_acts_per_turn := 0
	var _turn_acts := {}
	var guard_mates := false
	var guard_only_aid := 0

	func start_turn() -> void:
		_turn_acts.clear()
		super()

	func auto_battle_action(a: XActor) -> Array:
		if guard_only_aid > 0 and int(a.actor_id) == guard_only_aid:
			return [XDB.rec("Skills", GUARD_SKILL), a]
		if guard_mates and focus > 0 and int(a.actor_id) != focus:
			return [XDB.rec("Skills", GUARD_SKILL), a]
		return super(a)

	func act(u: XBattler, skill, target) -> Array:
		var k := int(u.actor_id) if u is XActor else -int(u.enemy_id)
		_turn_acts[k] = int(_turn_acts.get(k, 0)) + 1
		max_acts_per_turn = maxi(max_acts_per_turn, int(_turn_acts[k]))
		return super(u, skill, target)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--suite="):
			suites = Array(a.substr(8).split(",", false))
		elif a == "--allow-pre-merge":
			allow_pre_merge = true
		elif a.begins_with("--seed="):
			seed_num = int(a.substr(7))
		elif a.begins_with("--turns="):
			c_turns = int(a.substr(8))
	super()


func _dummy_fight(s: XState, n_foes: int, sd: int, turns_n: int, guard_mates := false, focus_aid := 0, exclude_aid := 0, guard_only_aid := 0) -> Dictionary:
	XState._become_current(s)
	for m in s.members():
		m.recover_all()
	seed(sd)
	var L := TeamBench.new()
	L.focus = focus_aid if focus_aid > 0 else int(s.members()[0].actor_id)
	L.guard_mates = guard_mates
	L.guard_only_aid = guard_only_aid
	L.setup(CT.dummy_troop(n_foes), s, XBattleRandom.create(XRandomStream.hex64(sd)))
	L.auto = true
	var ds: Array = L.alive(L.enemies).slice(0, n_foes)
	for e in L.enemies:
		if not ds.has(e):
			e.hp = 0.0
			e.add_state(1)
	for d in ds:
		# 用 31 层守层者正常血量量级（5e7），避免 1e11 血量放大百分比生命扣血
		d.add_param(0, 5e7 - float(d.param(0)))
		K._pin_def(d)
		d.add_param(2, 2000.0 - float(d.param(2)))
		d.add_param(4, 2000.0 - float(d.param(4)))
		d.param_mark_dirty()
		d.param_refresh()
		d.hp = d.mhp
	_drain(L, L.troop_events())
	for _r in turns_n:
		for d in ds:
			d.hp = d.mhp
		for m in L.actors:
			if m.is_alive():
				m.hp = m.mhp
				m.mp = m.mmp
		L.start_turn()
		L.take_turn_start_logs()
		_drain(L, L.troop_events())
		for _st in 60:
			if L.is_over():
				break
			var u = L.next_subject()
			if u == null:
				break
			if u is XActor:
				var p := L.auto_battle_action(u)
				L.act(u, p[0], p[1])
				_drain(L, [])
		if L.is_over():
			break
		L.end_turn()
		_drain(L, L.troop_events(null, true))
	var aborted := "" if (L.aborted == null or (L.aborted is bool and not L.aborted)) else str(L.aborted)
	var focus_dmg := float(L.dmg.get(L.focus, 0.0))
	var team_dmg := L.total()
	var others_dmg := 0.0
	for aid_k in L.dmg:
		if int(aid_k) != exclude_aid:
			others_dmg += float(L.dmg[aid_k])
	var max_a := L.max_acts_per_turn
	L.end_battle(0)
	return {
		"focus_dpt": roundi(focus_dmg / maxi(1, turns_n)),
		"team_dpt": roundi(team_dmg / maxi(1, turns_n)),
		"others_dpt": roundi(others_dmg / maxi(1, turns_n)),
		"max_acts": max_a,
		"aborted": aborted,
		"err": "",
	}


## 队友增益与御天光环同种子配对：只比另外三人的伤害（P2-6 + 派单第 5 条）
func _run_ally(crown: String) -> Array:
	var out := []
	# 1) 白色恶魔（108 奈叶）在场 vs 102 碧霄在场：只比另外三人 [1, 13, 120] 的伤害总和
	var n_res := {}
	var bs_n := 20261229 + seed_num * 37
	for tag in ["off", "on"]:
		_reset_crown_file(crown)
		var carrier_id := 108 if tag == "on" else 102
		var s: XState = _build_state("C", "lianyu", {"field": [1, carrier_id, 13, 120], "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", bs_n).state
		n_res[tag] = _dummy_fight(s, 1, bs_n, c_turns, false, 1, carrier_id)
	out.append({
		"suite": "ally", "case": "nanoha_aura", "seed": seed_num,
		"on_others_dpt": n_res.on.others_dpt, "off_others_dpt": n_res.off.others_dpt,
		"on_team_dpt": n_res.on.team_dpt, "off_team_dpt": n_res.off.team_dpt,
		"ratio": snappedf(float(n_res.on.others_dpt) / maxf(1.0, float(n_res.off.others_dpt)), 0.001),
		"team_ratio": snappedf(float(n_res.on.team_dpt) / maxf(1.0, float(n_res.off.team_dpt)), 0.001),
		"max_acts": maxi(int(n_res.on.max_acts), int(n_res.off.max_acts)),
		"aborted": n_res.on.aborted if n_res.on.aborted != "" else n_res.off.aborted, "err": "",
	})

	# 2) 麒麟啸风甲*御天麒麟（A134 → 4892 御天光环）：142 天海麒麟星穿 A134 vs 脱 A134，同种子配对只比另外三人 [1, 13, 120] 伤害与生命
	var q_res := {}
	var q_mhp := {}
	var ally_has_4892 := false
	var bs_q := 20261229 + seed_num * 41
	for tag in ["off", "on"]:
		_reset_crown_file(crown)
		var s: XState = _build_state("C", "lianyu", {"field": [1, 142, 13, 120], "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", bs_q).state
		XState._become_current(s)
		var c142: XActor = s.actor(142)
		# 清掉 142 自身可能已学的光环，确保只测 A134 赐予的 4892 御天光环
		for aura_id in [4892, 10616, 10615, 7434, 7435]:
			if c142.skill_ids.has(aura_id):
				c142.forget_skill(aura_id)
		var it134 := XGear.template("armor", 134)
		var slot := c142.equip_slots().find(int(it134.get("etypeId", 4)))
		if slot >= 0:
			if tag == "on":
				c142.equips[slot] = it134
				s.register_gear(it134)
			else:
				c142.equips[slot] = null
		XSkillShare.refresh(s, XPartySkills.records(s))
		for m in s.members():
			m.param_mark_dirty()
			m.refresh_passive()
			m.recover_all()
		var others_hp := 0.0
		for oid in [1, 13, 120]:
			var om: XActor = s.actor(oid)
			others_hp += float(om.mhp)
			if tag == "on" and om.skills().any(func(k): return int(k.id) == 4892):
				ally_has_4892 = true
		q_mhp[tag] = others_hp
		# 让 142 全程防御不消耗随机序列，确保另外三人 [1,13,120] 在完全相同的 RNG 序列下同种子配对
		q_res[tag] = _dummy_fight(s, 1, bs_q, c_turns, false, 1, 142, 142)
	var q_err := "" if ally_has_4892 else "qilin_4892_not_shared"
	var q_ratio = snappedf(float(q_res.on.others_dpt) / maxf(1.0, float(q_res.off.others_dpt)), 0.001) if ally_has_4892 else null
	out.append({
		"suite": "ally", "case": "qilin_aura", "seed": seed_num,
		"on_others_dpt": q_res.on.others_dpt, "off_others_dpt": q_res.off.others_dpt,
		"on_team_dpt": q_res.on.team_dpt, "off_team_dpt": q_res.off.team_dpt,
		"others_mhp_ratio": snappedf(float(q_mhp.on) / maxf(1.0, float(q_mhp.off)), 0.001),
		"ally_has_4892": ally_has_4892,
		"ratio": q_ratio,
		"max_acts": maxi(int(q_res.on.max_acts), int(q_res.off.max_acts)),
		"aborted": q_res.on.aborted if q_res.on.aborted != "" else q_res.off.aborted, "err": q_err,
	})
	return out


class B3BLogic extends T911B.BenchLogic:
	## 28 层守层者本身不含 w9 控制（7/8/9）和 w54 减益（12/13/14 等），在戴/不戴两侧对称由首领在奇数回合对非焦点队友追加 1 次状态招，
	## 走完整 lg.act 链路真实触发罗琳代受控制（bear/crush）与迪昂接过减益（take/shatter）。
	var inject_state_id := 0

	func end_turn() -> Array:
		var extra_logs := []
		if inject_state_id > 0 and int(st.turn) % 2 == 0:
			var foes: Array = alive(enemies)
			var mates: Array = alive(actors).filter(func(m): return int(m.actor_id) != focus_aid)
			if not foes.is_empty() and not mates.is_empty():
				var sk := {
					"id": 99000 + inject_state_id, "name": "首领施加状态", "stypeId": 1, "scope": 1,
					"hitType": 0, "successRate": 100, "repeats": 1, "mpCost": 0, "tpCost": 0, "tpGain": 0,
					"damage": {"type": 0, "elementId": 0, "formula": "0", "variance": 0, "critical": false},
					"effects": [{"code": 21, "dataId": inject_state_id, "value1": 1.0, "value2": 0.0}],
					"note": "", "meta": {},
				}
				extra_logs = note(act(foes[0], sk, mates[0]))
		return extra_logs + super()


## 批 3B 六人（9 罗琳、27 齐格鲁德、35 摇光、39 沙和尚、54 迪昂、89 虎姐）接 T911 首领台与固定打法（P1-3）
func _run_b3b(crown: String) -> Array:
	var out := []
	var list: Array = B3B_ACTORS.filter(func(x): return actors_arg.has(int(x))) if not actors_arg.is_empty() else B3B_ACTORS.duplicate()
	if list.is_empty():
		list = B3B_ACTORS.duplicate()
	var saved_max_turns := max_turns
	max_turns = 12
	var fl := 28
	for aid in list:
		var pols: Array = P3B.KITS_B[int(aid)].on
		for pol in pols:
			var pair := {}
			var fired_on := {}
			var ab := ""
			for on in [false, true]:
				_reset_crown_file(crown)
				var bs := 20261222 + fl * 100 + seed_num
				var built := _build_state("B", "jiusi", {"field": [int(aid)] + T911B.MATES, "roles": T911B.ROLES, "helper": 71}, fl, 75, "war", bs)
				for a in built.state.battle_members():
					if int(a.actor_id) == int(aid):
						P3B.dress(a, on, "book")
				var logic := B3BLogic.new()
				logic.focus_aid = int(aid)
				logic.pol = str(pol)
				logic.inject_state_id = 9 if int(aid) == 9 else (12 if int(aid) == 54 else 0)
				var r := _fight_d271_floor(built.state, fl, "war", bs, logic)
				var turns := maxi(1, int(r.turns))
				var ab_raw = r.get("aborted", "")
				var ab_s := "" if (ab_raw == null or (ab_raw is bool and not ab_raw)) else str(ab_raw)
				if ab == "" and ab_s != "":
					ab = ab_s
				pair[on] = {
					"dpt": roundi(logic.focus_dmg / float(turns)),
					"team_dpt": roundi(logic.team_dmg / float(turns)),
					"won": bool(r.won), "turns": int(r.turns), "deaths": int(r.deaths),
					"casts": logic.st.casts, "fired": logic.fired,
				}
				if on:
					fired_on = logic.fired
			var trigger_count := 0
			for tk in B3B_TRIGGER_KEYS.get(int(aid), []):
				trigger_count += int(fired_on.get(tk, 0))
			var is_control_pol := int(aid) == 39 and str(pol) == "none"  # 39 不放护体对照组按设计不触发破盾
			var triggered := trigger_count > 0 or is_control_pol
			var ratio = snappedf(float(pair[true].dpt) / maxf(1.0, float(pair[false].dpt)), 0.001) if triggered else null
			var team_ratio = snappedf(float(pair[true].team_dpt) / maxf(1.0, float(pair[false].team_dpt)), 0.001) if triggered else null
			var err_s := "" if triggered else "b3b_no_trigger:%d:%s" % [int(aid), str(pol)]
			if not triggered:
				push_error("T984_C_B3B_NO_TRIGGER|actor=%d|pol=%s|seed=%d|fired=%s" % [int(aid), str(pol), seed_num, JSON.stringify(fired_on)])
			out.append({
				"suite": "b3b", "case": "b3b_%d_%s" % [int(aid), str(pol)],
				"actor": int(aid), "pol": str(pol), "floor": fl, "seed": seed_num,
				"on_dpt": pair[true].dpt, "off_dpt": pair[false].dpt,
				"on_team_dpt": pair[true].team_dpt, "off_team_dpt": pair[false].team_dpt,
				"on_won": pair[true].won, "off_won": pair[false].won,
				"control_policy": is_control_pol,
				"trigger_count": trigger_count, "fired": fired_on,
				"ratio": ratio, "team_ratio": team_ratio,
				"aborted": ab, "err": err_s,
			})
	max_turns = saved_max_turns
	return out


func _collect_t949(logs, out: Array) -> void:
	for r in logs:
		if r is Array:
			_collect_t949(r, out)
		elif r is Dictionary and str(r.get("type", "")) == "hit" and r.get("target") is XEnemy and not bool(r.get("reflected", false)):
			out.append(maxf(0.0, float(r.get("shown", {}).get("hp", r.get("hp", 0.0)))) + float(r.get("hit_extra", 0.0)))


## T949 确定性单次施放：必中、不暴击、不闪避、不反击、中性高血木桩（P2-6）
func _cast_t949(s: XState, a: XActor, sid: int, troop: int, sd: int) -> Array:
	var lg := T949.Det.new()
	lg.setup(troop, s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.enemies = [lg.enemies[0]]
	var e = lg.enemies[0]
	e.horseman = {}
	e._rates = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
	e.add_param(0, 1e11)
	e.param_mark_dirty()
	e.refresh_passive()
	e.hp = e.mhp
	a.recover_all()
	a.tp = 100.0
	a.cooldowns.clear()
	var segs := []
	_collect_t949(lg.act(a, XDB.rec("Skills", sid), e), segs)
	lg.end_battle(0)
	return [segs.reduce(func(x, y): return x + y, 0.0), segs.size()]


## T949 深渊六式 5 人对照（P2-6：对齐 t949_measure.gd 口径）
func _run_abyss6(crown: String) -> Array:
	var out := []
	var arts: Array = XTianqiAbyssSix.data().get("arts", [])
	var sd := 949 + (seed_num - 1) * 1000
	for aid in ABYSS6_FIVE:
		for art in arts:
			var sid := int(art.book[1])
			var fl := int(art.floor)
			var lv := XTianqiDrop.level_of(fl)
			var phys: bool = XTianqiGeneralBooks.spec(sid).damage.stats.has("atk")
			_reset_crown_file(crown)
			var mates := [13, 127, 96].map(func(m): return m if m != int(aid) else 12)
			var s: XState = _build_state("B", "jiusi", {"field": [int(aid)] + mates, "roles": ["输出", "坦克", "辅助", "辅助"], "helper": 71}, fl, lv, "war", sd).state
			for i in [1, 2, 3, 4]:
				s.set_battle_slot(i, 0)
			XState._become_current(s)
			var a: XActor = s.actor(int(aid))
			if (a.param(2) > a.param(4)) != phys:
				continue
			# 自带招：只看本人已会的凡技/玄技/天技，严格排除秘籍与通用书（T949 口径）
			var best_own := 0.0
			var best_own_id := 0
			for k in a.skill_ids.duplicate():
				var t := XTianqiSkillCategory.tier_of(a, int(k))
				if not t in ["fanji", "xuanji", "tianji"] or not XTianqiGeneralBooks.spec(int(k)).is_empty() or not XTianqiSkills.spec(int(k)).has("damage"):
					continue
				if not XSmartAI.for_opponent(XDB.rec("Skills", int(k))):
					continue
				var v := _cast_t949(s, a, int(k), int(art.troops[0]), sd)
				if float(v[0]) > best_own:
					best_own = float(v[0])
					best_own_id = int(k)
			a.learn_skill(sid)
			var plain_v := _cast_t949(s, a, sid, int(art.troops[0]), sd)
			a.learn_skill(int(art.boost[1]))
			var full_v := _cast_t949(s, a, sid, int(art.troops[0]), sd)
			out.append({
				"suite": "abyss6", "case": "a%d_f%d_s%d" % [int(aid), fl, sid],
				"actor": int(aid), "floor": fl, "seed": seed_num,
				"own_best": roundi(best_own), "own_skill": best_own_id,
				"six_plain": roundi(float(plain_v[0])), "six_best": roundi(float(full_v[0])), "six_skill": sid,
				"ratio": snappedf(float(full_v[0]) / maxf(1.0, best_own), 0.001),
				"plain_ratio": snappedf(float(plain_v[0]) / maxf(1.0, best_own), 0.001),
				"aborted": "", "err": "",
			})
	return out


func _run_aoe3(crown: String) -> Array:
	var out := []
	var list: Array = actors_arg if not actors_arg.is_empty() else AOE3_REPS.duplicate()
	for aid in list:
		var bs: int = 20261229 + int(aid) * 29 + seed_num
		var mates := MATES.map(func(m): return m if m != int(aid) else 12)
		_reset_crown_file(crown)
		var s1: XState = _build_state("C", "lianyu", {"field": [int(aid)] + mates, "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", bs).state
		var r1 := _dummy_fight(s1, 1, bs, c_turns, true, int(aid))
		_reset_crown_file(crown)
		var s3: XState = _build_state("C", "lianyu", {"field": [int(aid)] + mates, "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", bs).state
		var r3 := _dummy_fight(s3, 3, bs, c_turns, true, int(aid))
		out.append({
			"suite": "aoe3", "case": "aoe3_%d" % int(aid), "actor": int(aid), "seed": seed_num,
			"dpt_1": r1.focus_dpt, "dpt_3": r3.focus_dpt,
			"aoe_ratio": snappedf(float(r3.focus_dpt) / maxf(1.0, float(r1.focus_dpt)), 0.001),
			"ratio": snappedf(float(r3.focus_dpt) / maxf(1.0, float(r1.focus_dpt)), 0.001),
			"aborted": r3.aborted if r3.aborted != "" else r1.aborted, "err": "",
		})
	return out


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t984_c_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t984_c_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown

	_reset_crown_file(crown)
	var probe_s: XState = _build_state("C", "lianyu", {"field": [1, 102, 13, 120], "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", 20261229).state
	XState._become_current(probe_s)
	var pf := PF.enforce(probe_s, allow_pre_merge, "group_c")
	if not bool(pf.ok) and not allow_pre_merge:
		_cleanup_crown(crown, prev)
		if out_path != "":
			var dir := out_path.get_base_dir()
			if dir != "":
				DirAccess.make_dir_recursive_absolute(dir)
			var fh := FileAccess.open(out_path, FileAccess.WRITE)
			if fh != null:
				fh.store_string(JSON.stringify({"group": "C", "suites": suites, "preflight": pf, "rows": [], "err": "preflight_failed"}, " "))
				fh.close()
		get_tree().quit.call_deferred(2)
		return

	var rows := []
	if suites.has("ally"):
		var r := _run_ally(crown)
		rows.append_array(r)
		print("T984_C_SUB|ally|%d" % r.size())
	if suites.has("b3b"):
		var r := _run_b3b(crown)
		rows.append_array(r)
		print("T984_C_SUB|b3b|%d" % r.size())
	if suites.has("abyss6"):
		var r := _run_abyss6(crown)
		rows.append_array(r)
		print("T984_C_SUB|abyss6|%d" % r.size())
	if suites.has("aoe3"):
		var r := _run_aoe3(crown)
		rows.append_array(r)
		print("T984_C_SUB|aoe3|%d" % r.size())
	_cleanup_crown(crown, prev)
	if out_path != "":
		var dir := out_path.get_base_dir()
		if dir != "":
			DirAccess.make_dir_recursive_absolute(dir)
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		if fh != null:
			fh.store_string(JSON.stringify({"group": "C", "suites": suites, "seed": seed_num, "preflight": pf, "pre_merge_missing": pf.get("missing", []), "rows": rows}, " "))
			fh.close()
	print("T984_C_DONE|seed=%d|rows=%d" % [seed_num, rows.size()])
	get_tree().quit.call_deferred(0)
