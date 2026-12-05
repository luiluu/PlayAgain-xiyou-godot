extends Node
## 【小A·T675】天启篇符文之语全角色×层段矩阵探针（2K，预算稿 v0.16 六.5／九.6 甲＋附表一 2K＋D290）。
## 只读游戏规则与数据表，不修改正式数据。不是专项（不在 tests/ 顶层，检查.sh 不跑）。
## 用法（必带 --audio-driver Dummy）：
##   03_再刷重制_Godot/07_开发环境/godot --headless --audio-driver Dummy --path 03_再刷重制_Godot/01_Godot工程 \
##     -s res://tests/test_main_loop.gd res://tests/virtual_player/t675_runeword_matrix_probe.tscn -- \
##     [--actors=t527|all|1,2,95,...] [--seeds=1,2,3] [--out=<json>]

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const T527_ACTORS := [3, 12, 18, 1, 2, 22, 152, 163, 167, 168, 169, 171, 172, 173, 175, 176, 177, 179, 180, 95, 107, 108, 122]

# 1～30 层进度标尺 v0.2 的五分段 ＋ 31～36 毕业档
const SEGMENTS := [
	{"key": "seg1", "name": "段一(1~5层)",   "floor": 5,  "lv": 15, "max_tier": 0, "req_lv": 15},
	{"key": "seg2", "name": "段二(6~11层)",  "floor": 11, "lv": 30, "max_tier": 1, "req_lv": 30},
	{"key": "seg3", "name": "段三(12~18层)", "floor": 18, "lv": 48, "max_tier": 2, "req_lv": 48},
	{"key": "seg4", "name": "段四(19~25层)", "floor": 25, "lv": 65, "max_tier": 2, "req_lv": 65},
	{"key": "seg5", "name": "段五(26~30层)", "floor": 30, "lv": 75, "max_tier": 3, "req_lv": 75},
	{"key": "grad", "name": "毕业(31~36层)", "floor": 36, "lv": 81, "max_tier": 3, "req_lv": 80},
]

# 176 屠苏按形态分组（T527 留题，协调口径：按武装形态分开算，报告里各形态都列出来）
const TUSU_FORMS := {
	"arm":     [10315, 10314, 10312, 10318, 10313, 10317],  # 武装形态 6 招
	"support": [10323, 10319],                              # 支援形态 2 招
	"body":    [10324, 10325],                              # 本体形态 2 招
}

var actors_arg := "t527"
var seeds: Array = [1, 2, 3]
var out_path := ""
var _variant_re: RegEx = null
var _base_line := {}
var _six_dim := {}
var _shared_state: XState = null
var _shared_logic: XBattleLogic = null
var _weapon_by_wt := {}


## 同种子分位数耦合流（Common Random Numbers）：不同种子生成不同随机序列，
## 但在同一 (seed, skill) 下对「有符文 vs 无符文」保持同一相对浮动分位，消除 next_int_inclusive 模数漂移。
class CoupledStream extends XRandomStream:
	var _src: XRandomStream
	static func from_seed(seed_hex: String) -> CoupledStream:
		var c := CoupledStream.new()
		c.domain = "rule"
		c._src = XRandomStream.create(seed_hex, "rule")
		return c
	func _take(kind: String, reason: String, event_key: String):
		draws += 1
		return _src._take(kind, reason, event_key)
	func next_int_inclusive(lo: int, hi: int, reason: String, event_key := "") -> int:
		var u := float(_src.next_float(reason, event_key))
		return lo + clampi(floori(float(hi - lo + 1) * u), 0, hi - lo)


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t675_runeword_matrix_probe"):  # T689：量数一律关测试模式，关不掉就拒跑
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actors="):
			actors_arg = a.substr(9)
		elif a.begins_with("--seeds="):
			seeds = Array(a.substr(8).split(",")).map(func(x): return int(x))
		elif a.begins_with("--out="):
			out_path = a.substr(6)
	_variant_re = RegEx.create_from_string("\\s+\\d+%$")
	var bl_path := "res://modes/xiyou/tianqi_data/base_line.json"
	if FileAccess.file_exists(bl_path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(bl_path))
		if parsed is Dictionary:
			_base_line = parsed.get("actors", {})
	var sd_path := "res://modes/xiyou/tianqi_data/six_dim.json"
	if FileAccess.file_exists(sd_path):
		var parsed2 = JSON.parse_string(FileAccess.get_file_as_string(sd_path))
		if parsed2 is Dictionary:
			_six_dim = parsed2.get("actors", {})
	for r in XDB.table("Weapons"):
		if r is Dictionary and str(r.get("name", "")) != "" and float((r.get("params", [0,0,0]) as Array)[2]) > 0.0:
			var wt := int(r.get("wtypeId", 0))
			if wt > 0 and not _weapon_by_wt.has(wt):
				_weapon_by_wt[wt] = int(r.id)
	_run.call_deferred()


func _actor_ids() -> Array:
	if actors_arg == "t527":
		return T527_ACTORS.duplicate()
	if actors_arg == "all":
		var ids := []
		for k in _base_line:
			ids.append(int(k))
		for extra in [181, 182]:
			if not ids.has(extra):
				ids.append(extra)
		ids.sort()
		return ids
	var out := []
	for p in actors_arg.split(","):
		var n := int(p.strip_edges())
		if n > 0:
			out.append(n)
	return out


func _actor_role(aid: int) -> String:
	if aid == 181 or aid == 182:
		return "输出"
	return str((_base_line.get(str(aid), {}) as Dictionary).get("role", "输出"))


func _actor_tier(aid: int) -> String:
	if aid == 181 or aid == 182:
		return "super"
	return str((_six_dim.get(str(aid), {}) as Dictionary).get("class", "weak"))


func _pick_weapon_id(aid: int, a: XActor) -> int:
	# 优先挑角色能装备的通用武器（非专武、有攻击力）
	var prefer := {
		95: 11, 122: 11, 163: 5, 167: 6, 1: 2, 2: 6, 22: 5, 3: 6, 12: 2, 18: 2,
		168: 2, 173: 5, 172: 11, 11: 4, 180: 6, 152: 2, 175: 2, 108: 6, 171: 2,
		176: 2, 177: 6, 169: 11, 107: 9, 179: 2, 181: 2, 182: 2,
	}
	var wt := int(prefer.get(aid, 0))
	if wt <= 0:
		for tr in a.all_traits():
			if tr is Dictionary and int(tr.get("code", 0)) == 51:
				var tid := int(tr.get("dataId", 0))
				if tid > 0 and _weapon_by_wt.has(tid):
					wt = tid
					break
	if wt <= 0:
		wt = 2
	return int(_weapon_by_wt.get(wt, 1))


func _collect_cycle_skills(aid: int, a: XActor, form_key := "") -> Dictionary:
	# 收集本角色主动伤害招、治疗招、护盾招；去重多档耗蓝变体（同 T527）
	var cand_ids := {}
	if aid == 176 and form_key != "" and TUSU_FORMS.has(form_key):
		for sid in TUSU_FORMS[form_key]:
			cand_ids[int(sid)] = true
	else:
		for sid in a.skill_ids:
			cand_ids[int(sid)] = true
		# 补上改写表里 actor == aid 的全部招式（含形态／被动触发／转换技能）
		var all_sk = XTianqiSkills.data().get("skills", {})
		if all_sk is Dictionary:
			for k in all_sk:
				var sp0 = all_sk[k]
				if sp0 is Dictionary and int(sp0.get("actor", 0)) == aid:
					cand_ids[int(k)] = true
		# 补上改写表里归本角色的形态／强制招（从 skill_rework 里的 skills 查 actor / class 学习或专属区间）
		if aid == 176:
			for fk in TUSU_FORMS:
				for sid in TUSU_FORMS[fk]:
					cand_ids[int(sid)] = true
		elif aid == 180:
			for sid in [10634, 10635, 10636, 10638, 10639, 10640, 10641, 10642]:
				cand_ids[sid] = true
		elif aid == 175:
			for sid in [10290, 10291, 10292, 10293, 10294]:
				cand_ids[sid] = true
		elif aid == 171:
			for sid in [10216, 10217, 10218, 10219, 10220, 10221, 10222, 10223]:
				cand_ids[sid] = true
		elif aid == 172:
			for sid in [10229, 10230, 10231, 10236, 10237, 10238]:
				cand_ids[sid] = true
		elif aid == 173:
			for sid in [10250, 10251, 10252, 10254, 10255, 10256, 10257, 10258, 10259, 10260, 10261, 10263]:
				cand_ids[sid] = true
		elif aid == 168:
			for sid in [10140, 10141, 10142, 10143, 10146, 10148, 10149, 10150, 10151]:
				cand_ids[sid] = true
		elif aid == 163:
			for sid in [9934, 9938, 9939, 10615]:
				cand_ids[sid] = true
		elif aid == 167:
			for sid in [10122, 10123, 10124, 10125, 10126]:
				cand_ids[sid] = true
		elif aid == 169:
			for sid in [10171, 10172, 10173, 10174]:
				cand_ids[sid] = true
		elif aid == 177:
			for sid in [10337, 10336, 10338]:
				cand_ids[sid] = true
		elif aid == 179:
			for sid in [10622, 10623]:
				cand_ids[sid] = true
		elif aid == 152:
			for sid in [9995, 9998]:
				cand_ids[sid] = true
		elif aid == 107:
			for sid in [5668, 5669, 5670, 5673]:
				cand_ids[sid] = true
		elif aid == 108:
			for sid in [5696, 5703, 5706, 5710]:
				cand_ids[sid] = true
	var dmg_skills := []
	var heal_skills := []
	var skip_kinds := ["被动", "心法", "领袖", "领袖说明", "血脉", "光环", "进阶", "功能", "全体增益", "复活", "复活全体"]
	for sid in cand_ids:
		if int(sid) <= 2:
			continue
		var sk := XDB.rec("Skills", int(sid))
		if sk.is_empty():
			continue
		var sp := XTianqiSkills.spec(int(sid))
		var kd := str(sp.get("kind", ""))
		if kd in skip_kinds:
			continue
		var dt := int((sk.get("damage", {}) as Dictionary).get("type", 0))
		if dt in [1, 5]:
			dmg_skills.append(sk)
		elif dt == 3:
			heal_skills.append(sk)
	return {"dmg": dmg_skills, "heal": heal_skills}


func _dedup_by_variant(skills: Array, vals: Dictionary) -> Array:
	# 同一招的多档耗蓝变体与同名不同号只留最高伤害档（同 T527 cycle_moves）
	var by_key := {}
	for sk in skills:
		var sid := int(sk.id)
		var v := float(vals.get(sid, 0.0))
		if v <= 0.0:
			continue
		var nm := str(sk.get("name", ""))
		var norm := _variant_re.sub(nm, "", true).strip_edges()
		if norm == "":
			norm = "#" + str(sid)
		if not by_key.has(norm) or v > float(by_key[norm].val):
			by_key[norm] = {"sk": sk, "val": v}
	var out := []
	for k in by_key:
		out.append(by_key[k].sk)
	return out


func _build_actor_env(aid: int, seg: Dictionary, sd: int) -> Dictionary:
	if _shared_state == null:
		_shared_state = Kit.new_game("lianyu")
		XState.current = _shared_state
		_shared_logic = XBattleLogic.new()
		_shared_logic.setup(2, _shared_state, XBattleRandom.create("t675_base_dummy"))
	var s := _shared_state
	XState.current = s
	s.party = [aid]
	var a: XActor = s.actor(aid)
	a.change_level(int(seg.lv))
	var wid := _pick_weapon_id(aid, a)
	XGear.force_roll = 0.5
	var gw := XGear.create("weapon", wid, s)
	var ga := XGear.create("armor", 852, s)
	XGear.force_roll = -1.0
	gw["instanceId"] = "m_w_%d_%s_%d" % [aid, seg.key, sd]
	ga["instanceId"] = "m_a_%d_%s_%d" % [aid, seg.key, sd]
	gw["upgradeSlots"] = 12
	gw["originalUpgradeSlots"] = 12
	ga["upgradeSlots"] = 12
	ga["originalUpgradeSlots"] = 12
	gw["meta"] = (gw.get("meta", {}) as Dictionary).duplicate()
	ga["meta"] = (ga.get("meta", {}) as Dictionary).duplicate()
	gw["meta"]["req_level"] = str(int(seg.req_lv))
	ga["meta"]["req_level"] = str(int(seg.req_lv))
	# 给拟上线随机词条（模拟本层段最高配：终伤＋技能伤，验独立乘区不被词条稀释）
	var tier_aff := 1 if int(seg.floor) <= 11 else (2 if int(seg.floor) <= 18 else (3 if int(seg.floor) <= 25 else 4))
	gw["tianqi_affixes"] = [{"key": "final_dmg", "value": tier_aff * 8}, {"key": "skill_dmg", "value": tier_aff * 12}]
	ga["tianqi_affixes"] = [{"key": "atk_pct", "value": tier_aff * 5}, {"key": "mat_pct", "value": tier_aff * 5}]
	var w_slot := a.equip_slots().find(1)
	var a_slot := a.equip_slots().find(4)
	if w_slot >= 0:
		a.equips[w_slot] = gw
	if a_slot >= 0:
		a.equips[a_slot] = ga
	a.zhenqi.erase(XTianqiRunewords.ZHENQI_SLOT_KEY)
	a.refresh_passive()
	a.param_mark_dirty()
	a.recover_all()
	var logic := _shared_logic
	logic.actors = [a]
	var e0: XEnemy = logic.enemies[0]
	e0.mhp = 100000000
	e0.hp = 100000000
	return {"s": s, "a": a, "e": e0, "logic": logic, "gw": gw, "ga": ga, "w_slot": w_slot, "a_slot": a_slot}


func _skill_hits(sk: Dictionary) -> int:
	# 估算整次施放命中段数（与单段上限拆段口径对齐：先看改写表 seq 的 split_effects／keep_effects，再看 repeats）
	var sid := int(sk.get("id", 0))
	var sp := XTianqiSkills.spec(sid)
	var seq = sp.get("seq", [])
	if seq is Array and not (seq as Array).is_empty():
		var n := 0
		for op in seq:
			if op is Dictionary:
				var k := str(op.get("op", ""))
				if k == "split_effects" or k == "keep_effects":
					n = maxi(n, int(op.get("n", 1)))
				elif k == "action_effects":
					n = maxi(n, int(op.get("n", 1)))
		if n > 0:
			return n
	var rep := maxi(1, int(sk.get("repeats", 1)))
	var ta = sk.get("targetAction", [])
	if ta is Array and not (ta as Array).is_empty():
		var ae := 0
		for line in ta:
			if str(line).to_lower().strip_edges().begins_with("action effect"):
				ae += 1
		if ae > 0:
			return ae * rep
	return rep


func _eval_cycle(skills: Array, a: XActor, target: XBattler, logic: XBattleLogic, sd: int, aid: int, seg_key: String, is_heal: bool) -> Dictionary:
	# 同种子流逐招实算 XDamage.calculate（按整次施放段数合计，用分位数耦合流 CoupledStream 消除 variance 模数漂移），返回 {total, by_skill}
	var seed_hex := "%016x" % (int(sd) * 1000003 + aid * 997 + seg_key.hash())
	seed(int(sd) * 100003 + aid * 31)
	var rand := XBattleRandom.create(seed_hex)
	rand.rule = CoupledStream.from_seed(seed_hex)
	logic.random = rand
	var saved_gojo := XGojo.ai_preview
	if aid == 180:
		XGojo.add_marks(null, a, 3, 3)
		XGojo.ai_preview = true
	var tot := 0.0
	var by_sk := {}
	for sk in skills:
		var sid := int(sk.id)
		var hits := 1 if is_heal else _skill_hits(sk)
		var res := XDamage.calculate(sk, a, target, {"tianqi_logic": logic, "variance": true, "random": rand.rule, "critical": false})
		var v := (absf(float(res.settled)) if is_heal else maxf(0.0, float(res.settled))) * float(hits)
		tot += v
		by_sk[sid] = v
	if aid == 180:
		XGojo.ai_preview = saved_gojo
	return {"total": tot, "by_skill": by_sk}


func _attach_rw(g_base: Dictionary, rec: Dictionary, tag: String) -> Dictionary:
	var g := g_base.duplicate(true)
	g["instanceId"] = str(g_base.get("instanceId", "")) + "_" + tag
	g["runewords"] = [int(rec.id)]
	g["runewordName"] = str(rec.name)
	g["_rw_clean"] = true
	return g


func _measure_one(aid: int, form_key := "") -> Dictionary:
	var role := _actor_role(aid)
	var tier_cls := _actor_tier(aid)
	var aname := str(XDB.rec("Actors", aid).get("name", ""))
	if aname == "":
		aname = str((_base_line.get(str(aid), {}) as Dictionary).get("name", "角色" + str(aid)))
	var seg_rows := {}
	var all_recs := XTianqiRunewords.all_recipes()

	for seg in SEGMENTS:
		var skey: String = seg.key
		var max_t := int(seg.max_tier)
		if max_t == 0:
			seg_rows[skey] = {"status": "未开放", "max_tier": 0}
			continue

		# 筛出本层段开放且有数值的候选配方（按 (stat_kind, max_pct) 去重，每个 stat_kind 取最高档代表配方）
		var best_rep := {}
		for r in all_recs:
			if int(r.tier) > max_t or int(r.pct) <= 0:
				continue
			var sk_k := str(r.stat_kind)
			if not best_rep.has(sk_k) or int(r.pct) > int(best_rep[sk_k].pct):
				best_rep[sk_k] = r

		var per_seed := []
		var legacy_per_seed := []
		var mode_used := "damage"
		var best_rec_seen := {}
		var move_cnt := 0

		# 每格建一次角色与装备环境（3 个种子共用同一合法配装，仅换战斗随机流）
		var env := _build_actor_env(aid, seg, 0)
		var a: XActor = env.a
		var e0: XEnemy = env.e
		var logic: XBattleLogic = env.logic
		var gw: Dictionary = env.gw
		var ga: Dictionary = env.ga
		var w_slot: int = env.w_slot
		var a_slot: int = env.a_slot
		var raw_sk := _collect_cycle_skills(aid, a, form_key)
		XTianqiRunewords.ENABLED = true
		XTianqiRunewords.STANDALONE = true
		XTianqiRunewords.STONE_TRANSITION = true
		var pre_d := _eval_cycle(raw_sk.dmg, a, e0, logic, int(seeds[0]), aid, skey, false)
		var dmg_dedup := _dedup_by_variant(raw_sk.dmg, pre_d.by_skill)
		if dmg_dedup.is_empty():
			var sk1 := XDB.rec("Skills", 1)
			if not sk1.is_empty():
				dmg_dedup = [sk1]
				pre_d = _eval_cycle(dmg_dedup, a, e0, logic, int(seeds[0]), aid, skey, false)
		var heal_dedup := []
		if not raw_sk.heal.is_empty():
			var pre_h := _eval_cycle(raw_sk.heal, a, a, logic, int(seeds[0]), aid, skey, true)
			heal_dedup = _dedup_by_variant(raw_sk.heal, pre_h.by_skill)
		move_cnt = dmg_dedup.size()

		# 按种子 0 预筛本层段最对口的合法配方，再逐种子用真 XDamage.calculate 实算「有它 vs 没它」
		var picked_r := {}
		var picked_mode := "damage"
		var picked_est := -1.0
		var pre_dmg_tot := 0.0
		for sk in dmg_dedup:
			pre_dmg_tot += float(pre_d.by_skill.get(int(sk.id), 0.0))
		var pre_heal_map: Dictionary = _eval_cycle(heal_dedup, a, a, logic, int(seeds[0]), aid, skey, true).by_skill if not heal_dedup.is_empty() else {}
		var pre_heal_tot := 0.0
		for sk in heal_dedup:
			pre_heal_tot += float(pre_heal_map.get(int(sk.id), 0.0))
		for sk_k in best_rep:
			var rec: Dictionary = best_rep[sk_k]
			var kmode := str((XTianqiRunewords.table().get("stat_kinds", {}).get(sk_k, {}) as Dictionary).get("mode", ""))
			if kmode == "damage" and pre_dmg_tot > 0.0:
				var hit_sum := 0.0
				for sk in dmg_dedup:
					if XTianqiRunewords.matches_skill(sk_k, sk):
						hit_sum += float(pre_d.by_skill.get(int(sk.id), 0.0))
				var est := (hit_sum / pre_dmg_tot) * float(rec.pct)
				if est > picked_est:
					picked_est = est
					picked_r = rec
					picked_mode = "damage"
		# 辅助位（或无伤害招角色）再检治疗量配方；输出／均衡位只按攻类伤害验（不拿自疗遮盖输出）
		if (role == "辅助" or pre_dmg_tot <= 0.0) and best_rep.has("heal") and pre_heal_tot > 0.0:
			var rec_h: Dictionary = best_rep["heal"]
			var hit_h := 0.0
			for sk in heal_dedup:
				if XTianqiRunewords.matches_skill("heal", sk):
					hit_h += float(pre_heal_map.get(int(sk.id), 0.0))
			var est_h := (hit_h / pre_heal_tot) * float(rec_h.pct)
			if est_h > picked_est:
				picked_est = est_h
				picked_r = rec_h
				picked_mode = "heal"
		if best_rep.has("guard") and role == "坦克" and picked_est < 8.0:
			var gr: Dictionary = best_rep["guard"]
			var est_g := (1.0 / (1.0 - float(gr.pct) / 100.0) - 1.0) * 100.0
			if est_g > picked_est:
				picked_est = est_g
				picked_r = gr
				picked_mode = "guard"

		best_rec_seen = picked_r
		mode_used = picked_mode
		var g_rw_w := _attach_rw(gw, picked_r, "rw") if (not picked_r.is_empty() and str(picked_r.slot) == "weapon") else gw
		var g_rw_a := _attach_rw(ga, picked_r, "rw") if (not picked_r.is_empty() and str(picked_r.slot) == "armor") else ga

		for sd in seeds:
			var best_gain := 0.0
			var best_base_v := 0.0
			var best_rw_v := 0.0
			XTianqiRunewords.ENABLED = true
			XTianqiRunewords.STANDALONE = true
			XTianqiRunewords.STONE_TRANSITION = true
			if picked_mode == "guard" and not picked_r.is_empty():
				if w_slot >= 0:
					a.equips[w_slot] = gw
				if a_slot >= 0:
					a.equips[a_slot] = ga
				a.refresh_passive()
				a.add_state(2)
				var g_no := XDamage.calculate(XDB.rec("Skills", 1), e0, a, {"tianqi_logic": logic, "variance": false, "critical": false})
				if w_slot >= 0:
					a.equips[w_slot] = g_rw_w
				if a_slot >= 0:
					a.equips[a_slot] = g_rw_a
				a.refresh_passive()
				var g_rw := XDamage.calculate(XDB.rec("Skills", 1), e0, a, {"tianqi_logic": logic, "variance": false, "critical": false})
				a.remove_state(2)
				best_base_v = float(g_no.settled)
				best_rw_v = float(g_rw.settled)
				best_gain = (best_base_v / maxf(1.0, best_rw_v) - 1.0) * 100.0 if best_base_v > 0.0 else 0.0
			else:
				var is_h := (picked_mode == "heal")
				var sk_list := heal_dedup if is_h else dmg_dedup
				var tgt: XBattler = a if is_h else e0
				if w_slot >= 0:
					a.equips[w_slot] = gw
				if a_slot >= 0:
					a.equips[a_slot] = ga
				a.refresh_passive()
				var ev0 := _eval_cycle(sk_list, a, tgt, logic, int(sd), aid, skey, is_h)
				if not picked_r.is_empty():
					if w_slot >= 0:
						a.equips[w_slot] = g_rw_w
					if a_slot >= 0:
						a.equips[a_slot] = g_rw_a
					a.refresh_passive()
					var ev1 := _eval_cycle(sk_list, a, tgt, logic, int(sd), aid, skey, is_h)
					best_base_v = float(ev0.total)
					best_rw_v = float(ev1.total)
					best_gain = ((best_rw_v - best_base_v) / best_base_v) * 100.0 if best_base_v > 0.0 else 0.0

			# 旧规则对照（仅毕业档 grad 记：2K 关、旧合用封顶 CAP_NINE 下，把原版模板 note/traits/yep 真正合并到武器上，再在九线已满基线下看增幅）
			var leg_pct := 0.0
			if skey == "grad" and not picked_r.is_empty() and picked_mode == "damage" and w_slot >= 0:
				XTianqiRunewords.ENABLED = false
				var g_cap := gw.duplicate(true)
				g_cap["instanceId"] = str(gw.instanceId) + "_leg0"
				g_cap["note"] = str(g_cap.get("note", "")) + "\n<globalHarmRi: +40%>\n<skillTypeDvup: 1, +20%>"
				a.equips[w_slot] = g_cap
				if a_slot >= 0:
					a.equips[a_slot] = ga
				a.refresh_passive()
				var l0 := _eval_cycle(dmg_dedup, a, e0, logic, int(sd), aid, skey, false)
				var lg := g_cap.duplicate(true)
				lg["instanceId"] = str(gw.instanceId) + "_leg1"
				var db_r := {}
				for rr in XDB.table("Runewords"):
					if rr is Dictionary and int(rr.get("id", 0)) == int(picked_r.id):
						db_r = rr
						break
				var tid := int(db_r.get("weapon", 0)) if not db_r.is_empty() else 0
				if tid > 0:
					var tpl := XDB.rec("Weapons", tid)
					if not tpl.is_empty():
						lg.note = str(lg.note) + "\n" + str(tpl.note)
						XGear.merge_yep(lg, tpl)
				lg["runewords"] = [int(picked_r.id)]
				lg["runewordName"] = str(picked_r.name)
				a.equips[w_slot] = lg
				a.refresh_passive()
				var l1 := _eval_cycle(dmg_dedup, a, e0, logic, int(sd), aid, skey, false)
				leg_pct = ((float(l1.total) - float(l0.total)) / maxf(1.0, float(l0.total))) * 100.0
				XTianqiRunewords.ENABLED = true

			per_seed.append({
				"seed": int(sd),
				"gain_pct": snappedf(best_gain, 0.01),
				"recipe_id": int(picked_r.get("id", 0)),
				"recipe_name": str(picked_r.get("name", "")),
				"stat_kind": str(picked_r.get("stat_kind", "")),
				"pct": int(picked_r.get("pct", 0)),
				"mode": picked_mode,
				"base": snappedf(best_base_v, 0.1),
				"with_rw": snappedf(best_rw_v, 0.1),
			})
			legacy_per_seed.append(snappedf(leg_pct, 0.01))

		var gs := per_seed.map(func(x): return float(x.gain_pct))
		gs.sort()
		var med := float(gs[gs.size() / 2])
		var status := "过线" if med >= 8.0 else ("过渡档" if max_t < 3 else "无合格配法")
		seg_rows[skey] = {
			"status": status,
			"max_tier": max_t,
			"median_gain_pct": snappedf(med, 0.01),
			"best_id": int(best_rec_seen.get("id", 0)),
			"best_name": str(best_rec_seen.get("name", "")),
			"stat_kind": str(best_rec_seen.get("stat_kind", "")),
			"pct": int(best_rec_seen.get("pct", 0)),
			"mode": mode_used,
			"moves": move_cnt,
			"seeds": per_seed,
			"legacy_control_pct": legacy_per_seed,
		}

	return {
		"actor_id": aid,
		"form": form_key,
		"name": aname + ("" if form_key == "" else ("[" + form_key + "]")),
		"role": role,
		"tier": tier_cls,
		"segments": seg_rows,
	}


func _run() -> void:
	XMessageBox.auto = true
	var saved_deck := XTianqiElements.DECK
	XTianqiElements.DECK = false  # 矩阵纯验招式类别覆盖，关牌局免受随机元素免疫干扰
	var ids := _actor_ids()
	var rows := []
	for aid in ids:
		var id := int(aid)
		if id == 176:
			# 协调口径：屠苏按武装形态分开算，各形态都列出来
			for fk in ["arm", "support", "body"]:
				rows.append(_measure_one(id, fk))
			rows.append(_measure_one(id, ""))  # 全并对照
		else:
			rows.append(_measure_one(id, ""))
	# 统计满档（grad）达标情况
	var grad_pass := 0
	var grad_fail := []
	for r in rows:
		if int(r.actor_id) == 176 and str(r.form) != "arm":
			continue  # 176 屠苏主格取最对口的武装形态，其余形态单列报告
		var g: Dictionary = r.segments.grad
		if str(g.status) == "过线":
			grad_pass += 1
		else:
			grad_fail.append({"actor_id": r.actor_id, "name": r.name, "role": r.role, "med": g.median_gain_pct, "best": g.best_name, "kind": g.stat_kind, "moves": g.moves})
	var out := {
		"actors_arg": actors_arg,
		"seeds": seeds,
		"count": rows.size(),
		"grad_pass": grad_pass,
		"grad_fail_count": grad_fail.size(),
		"grad_fail": grad_fail,
		"rows": rows,
	}
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(out, " "))
	print("MATRIX_SUMMARY=" + JSON.stringify({"count": rows.size(), "grad_pass": grad_pass, "grad_fail_count": grad_fail.size(), "grad_fail": grad_fail}))
	XTianqiElements.DECK = saved_deck
	XState.current = null
	get_tree().quit.call_deferred(0)
