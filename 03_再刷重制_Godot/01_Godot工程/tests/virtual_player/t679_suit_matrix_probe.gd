extends Node
## 【小A·T679】天启篇原版套装 2F 全角色×层段套装矩阵探针（预算稿 v0.16 六.5／附表一 2F＋D290）。
## 只读游戏规则与数据表，不修改正式数据与掉落逻辑。不是专项（不在 tests/ 顶层，检查.sh 不跑）。
## 必带 --audio-driver Dummy 与临时 HOME，继承 T689 VP_TEST_MODE 护栏。
##
## 用法：
##   03_再刷重制_Godot/07_开发环境/godot --headless --audio-driver Dummy --path 03_再刷重制_Godot/01_Godot工程 \
##     -s res://tests/test_main_loop.gd res://tests/virtual_player/t679_suit_matrix_probe.tscn -- \
##     [--actors=t527|all|1,2,95,...] [--seeds=1,2,3] [--reach=<json>] [--brand-links=0|1] [--out=<json>]

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const T527_ACTORS := [3, 12, 18, 1, 2, 22, 152, 163, 167, 168, 169, 171, 172, 173, 175, 176, 177, 179, 180, 95, 107, 108, 122]

# 1～30 层进度标尺 v0.2 五分段 ＋ 31～36 毕业档
const SEGMENTS := [
	{"key": "seg1", "name": "段一(1~5层)",   "floor": 5,  "lv": 15, "req_lv": 15, "grad_open": false},
	{"key": "seg2", "name": "段二(6~11层)",  "floor": 11, "lv": 30, "req_lv": 30, "grad_open": false},
	{"key": "seg3", "name": "段三(12~18层)", "floor": 18, "lv": 48, "req_lv": 48, "grad_open": false},
	{"key": "seg4", "name": "段四(19~25层)", "floor": 25, "lv": 65, "req_lv": 65, "grad_open": false},
	{"key": "seg5", "name": "段五(26~30层)", "floor": 30, "lv": 75, "req_lv": 75, "grad_open": true},
	{"key": "grad", "name": "毕业(31~36层)", "floor": 36, "lv": 80, "req_lv": 75, "grad_open": true},
]

const TUSU_FORMS := {
	"arm":     [10315, 10314, 10312, 10318, 10313, 10317],
	"support": [10323, 10319],
	"body":    [10324, 10325],
}

var actors_arg := "t527"
var seeds: Array = [1, 2, 3]
var reach_path := ""
var out_path := ""
var brand_links := 0  # 主口径 0（纯 2C 无金骨）；grad 附记金骨对照
var _variant_re: RegEx = null
var _base_line := {}
var _six_dim := {}
var _reach := {}
var _shared_state: XState = null
var _shared_logic: XBattleLogic = null
var _weapon_by_wt := {}
var _armor_by_et_at := {}
var _blank_armors := {}  # et -> template dict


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
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t679_suit_matrix_probe"):
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actors="):
			actors_arg = a.substr(9)
		elif a.begins_with("--seeds="):
			seeds = Array(a.substr(8).split(",")).map(func(x): return int(x))
		elif a.begins_with("--reach="):
			reach_path = a.substr(8)
		elif a.begins_with("--out="):
			out_path = a.substr(6)
		elif a.begins_with("--brand-links="):
			brand_links = int(a.substr(14))
	if reach_path == "":
		reach_path = ProjectSettings.globalize_path("res://").path_join("../../00_项目管理/归档/交付截图/luiluu_t679/suit_reachability.json")
	if not FileAccess.file_exists(reach_path):
		push_error("t679_suit_matrix_probe: 找不到可达层表 " + reach_path)
		get_tree().quit(2)
		return
	var r_parsed = JSON.parse_string(FileAccess.get_file_as_string(reach_path))
	if not (r_parsed is Dictionary):
		push_error("t679_suit_matrix_probe: 解析可达层表失败 " + reach_path)
		get_tree().quit(2)
		return
	_reach = r_parsed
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
		if r is Dictionary and str(r.get("name", "")) != "" and float((r.get("params", [0, 0, 0]) as Array)[2]) > 0.0:
			var wt := int(r.get("wtypeId", 0))
			if wt > 0 and not _weapon_by_wt.has(wt):
				_weapon_by_wt[wt] = int(r.id)
	for r in XDB.table("Armors"):
		if r is Dictionary and str(r.get("name", "")) != "":
			var et := int(r.get("etypeId", 0))
			var at := int(r.get("atypeId", 0))
			if et >= 2 and et <= 10 and at > 0:
				var k := "%d:%d" % [et, at]
				if not _armor_by_et_at.has(k):
					_armor_by_et_at[k] = int(r.id)
	print("T679_PROBE|actors=%s|seeds=%s|brand_links=%d|suits_in_reach=%d" % [actors_arg, str(seeds), brand_links, _reach.size()])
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


func _collect_cycle_skills(aid: int, a: XActor, form_key := "") -> Array:
	var cand_ids := {}
	if aid == 176 and form_key != "" and TUSU_FORMS.has(form_key):
		for sid in TUSU_FORMS[form_key]:
			cand_ids[int(sid)] = true
	else:
		for sid in a.skill_ids:
			cand_ids[int(sid)] = true
		var all_sk = XTianqiSkills.data().get("skills", {})
		if all_sk is Dictionary:
			for k in all_sk:
				var sp0 = all_sk[k]
				if sp0 is Dictionary and int(sp0.get("actor", 0)) == aid:
					cand_ids[int(k)] = true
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
	return dmg_skills


func _dedup_by_variant(skills: Array, vals: Dictionary) -> Array:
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


func _skill_hits(sk: Dictionary) -> int:
	var sid := int(sk.get("id", 0))
	var sp := XTianqiSkills.spec(sid)
	var seq = sp.get("seq", [])
	if seq is Array and not (seq as Array).is_empty():
		var n := 0
		for op in seq:
			if op is Dictionary:
				var k := str(op.get("op", ""))
				if k == "split_effects" or k == "keep_effects" or k == "action_effects":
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


func _ensure_shared() -> void:
	if _shared_state == null:
		_shared_state = Kit.new_game("lianyu")
		XState.current = _shared_state
		_shared_logic = XBattleLogic.new()
		_shared_logic.setup(2, _shared_state, XBattleRandom.create("t679_base_dummy"))
		XGear.force_roll = 0.5
		for et in range(2, 11):
			var aid_base := 0
			for at in [5, 1, 2, 3, 4]:
				var k := "%d:%d" % [et, at]
				if _armor_by_et_at.has(k):
					aid_base = int(_armor_by_et_at[k])
					break
			if aid_base > 0:
				var ga := XGear.create("armor", aid_base, _shared_state)
				ga["equipment"] = {"suits": [], "requirements": {}}
				ga["note"] = ""
				ga["traits"] = []
				ga["params"] = [0, 0, 0, 0, 0, 0, 0, 0]
				ga["tianqi_affixes"] = []
				_blank_armors[et] = ga
		XGear.force_roll = -1.0


func _build_actor_env(aid: int, seg: Dictionary) -> Dictionary:
	_ensure_shared()
	var s := _shared_state
	XState.current = s
	s.party = [aid]
	var a: XActor = s.actor(aid)
	a.change_level(int(seg.lv))
	var slots := a.equip_slots()
	for i in a.equips.size():
		a.equips[i] = null
	var et_to_slot := {}
	for i in slots.size():
		var et := int(slots[i])
		if et >= 1 and et <= 10 and not et_to_slot.has(et):
			et_to_slot[et] = i
	# 模拟本层段最高配随机词条（v0.16 六.5：别的线取本层段最高配，检验拟上线独立乘区不被稀释、进词条池被严重稀释）
	var tier_aff := 1 if int(seg.floor) <= 11 else (2 if int(seg.floor) <= 18 else (3 if int(seg.floor) <= 25 else 4))
	var wid := _pick_weapon_id(aid, a)
	XGear.force_roll = 0.5
	var base_equips := {}
	if et_to_slot.has(1):
		var gw := XGear.create("weapon", wid, s)
		gw["instanceId"] = "t679_w_%d_%s" % [aid, seg.key]
		gw["meta"] = (gw.get("meta", {}) as Dictionary).duplicate()
		gw["meta"]["req_level"] = str(int(seg.req_lv))
		gw["equipment"] = (gw.get("equipment", {}) as Dictionary).duplicate(true)
		gw["equipment"]["suits"] = []
		# 拟上线满配词条（武器＋防具共 8 条极品阶进攻词条口径，对齐 v0.16 六.5 最不利情形）
		gw["tianqi_affixes"] = [
			{"key": "final_damage", "value": tier_aff * 10, "tier": tier_aff},
			{"key": "skill_damage", "value": tier_aff * 12, "tier": tier_aff},
		]
		base_equips[1] = gw
	XGear.force_roll = -1.0
	for et in range(2, 11):
		if not et_to_slot.has(et) or not _blank_armors.has(et):
			continue
		var ga: Dictionary = (_blank_armors[et] as Dictionary).duplicate(true)
		ga["instanceId"] = "t679_a%d_%d_%s" % [et, aid, seg.key]
		ga["meta"] = {"req_level": str(int(seg.req_lv))}
		if et == 4:
			ga["tianqi_affixes"] = [
				{"key": "atk_pct", "value": tier_aff * 6, "tier": tier_aff},
				{"key": "mat_pct", "value": tier_aff * 6, "tier": tier_aff},
			]
		elif et == 5:
			# 全系元素随机词条满配（验证攻·本系进旧元素词条池时被稀释）
			var e_affs := []
			for ek in ["physical", "fire", "ice", "earth", "thunder", "nature", "arcane", "holy", "dark"]:
				e_affs.append({"key": "element_damage", "value": tier_aff * 15, "tier": tier_aff, "extra": {"element": ek}})
			ga["tianqi_affixes"] = e_affs
		base_equips[et] = ga
	_apply_equips(a, et_to_slot, base_equips, [], false)
	var logic := _shared_logic
	logic.actors = [a]
	var e0: XEnemy = logic.enemies[0]
	e0.mhp = 100000000
	e0.hp = 100000000
	return {"s": s, "a": a, "e": e0, "logic": logic, "et_to_slot": et_to_slot, "base_equips": base_equips}


func _apply_equips(a: XActor, et_to_slot: Dictionary, base_equips: Dictionary, combo: Array, cap_fill_weapon: bool) -> void:
	for et in base_equips:
		var slot := int(et_to_slot[et])
		var g: Dictionary = (base_equips[et] as Dictionary).duplicate(true)
		if cap_fill_weapon and et == 1:
			var lines := [str(g.get("note", "")), "<globalHarmRi: +40%>"]
			for e in range(1, 10):
				lines.append("<Element Amplify %d: +35%%>" % e)
			g["note"] = "\n".join(lines)
		a.equips[slot] = g
	for item_spec in combo:
		var sid := int(item_spec.sid)
		var sr: Dictionary = item_spec.slots_req
		# 取本套所有部件里的真实最低 req_level，只写到非武器槽（避免改变武器槽白板攻击力，同时 suit_tier 精确取全套最低阶）
		var min_req := 999
		for et_k in sr:
			min_req = mini(min_req, int(sr[et_k]))
		var applied_min := false
		for et_k in sr:
			var et := int(et_k)
			if not et_to_slot.has(et):
				continue
			var slot := int(et_to_slot[et])
			var g: Dictionary = a.equips[slot]
			var eq: Dictionary = g.get("equipment", {})
			var arr: Array = eq.get("suits", [])
			if not arr.has(sid):
				arr.append(sid)
			eq["suits"] = arr
			g["equipment"] = eq
			if et != 1:
				g["meta"]["req_level"] = str(min_req if not applied_min else int(sr[et_k]))
				applied_min = true
			a.equips[slot] = g
	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()
	a.recover_all()


func _eval_cycle(skills: Array, a: XActor, target: XBattler, logic: XBattleLogic, sd: int, aid: int, seg_key: String) -> Dictionary:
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
	var elem_of_sk := {}
	for sk in skills:
		var sid := int(sk.id)
		var hits := _skill_hits(sk)
		var res := XDamage.calculate(sk, a, target, {"tianqi_logic": logic, "variance": true, "random": rand.rule, "critical": false})
		var v := maxf(0.0, float(res.settled)) * float(hits)
		tot += v
		by_sk[sid] = v
		var eid := int(res.get("breakdown", {}).get("row", {}).get("element", 0))
		if XDamage.conversion_id(sk, a) != 0:
			var origs := XDamage.original_elements(sk, a)
			if not origs.is_empty() and int(origs[0]) > 0:
				eid = int(origs[0])
		elem_of_sk[sid] = eid
	if aid == 180:
		XGojo.ai_preview = saved_gojo
	return {"total": tot, "by_skill": by_sk, "elem_of_sk": elem_of_sk}


## 用按 (kind, et, at_or_wt) 缓存的真实 a.can_equip 检查部件合法性（加速 ~100x 且 100% 与 can_equip 等价）
func _can_equip_cached(a: XActor, part: Dictionary, cache: Dictionary, lv: int) -> bool:
	var req := int(part.get("req_lv", 0))
	if req > lv:
		return false
	var k := int(part.get("kind", 3))
	var did := int(part.get("id", 0))
	var raw_rec := XDB.rec("Weapons" if k == 2 else "Armors", did)
	if raw_rec.is_empty():
		return false
	var req_actors: Array = raw_rec.get("equipment", {}).get("requirements", {}).get("actors", [])
	if not req_actors.is_empty():
		var chk := raw_rec.duplicate()
		chk["kind"] = "weapon" if k == 2 else "armor"
		return a.can_equip(chk)
	var et := int(part.get("et", 0))
	var sub := int(part.get("wtype", 0)) if k == 2 else int(part.get("atype", 0))
	var ck := "%d:%d:%d" % [k, et, sub]
	if not cache.has(ck):
		var chk2 := raw_rec.duplicate()
		chk2["kind"] = "weapon" if k == 2 else "armor"
		chk2["meta"] = {"req_level": "1"}
		cache[ck] = a.can_equip(chk2)
	return bool(cache[ck])


func _combinations(arr: Array, k: int) -> Array:
	var res := []
	var n := arr.size()
	if k <= 0 or k > n:
		return res
	if k == n:
		res.append(arr.duplicate())
		return res
	var idx := []
	for i in range(k):
		idx.append(i)
	while true:
		var comb := []
		for i in idx:
			comb.append(arr[int(i)])
		res.append(comb)
		var pos := k - 1
		while pos >= 0 and int(idx[pos]) == pos + n - k:
			pos -= 1
		if pos < 0:
			break
		idx[pos] = int(idx[pos]) + 1
		for j in range(pos + 1, k):
			idx[j] = int(idx[j - 1]) + 1
	return res


func _reachable_suits_for(a: XActor, seg: Dictionary, et_to_slot: Dictionary) -> Array:
	var fl := int(seg.floor)
	var lv := int(seg.lv)
	var eq_cache := {}
	var tpl_suits: Dictionary = XTianqiSuits.template_table().get("suits", {})
	var out := []
	for sid_s in tpl_suits:
		var sid := int(sid_s)
		if sid == 143 or not _reach.has(sid_s):
			continue
		var rinfo: Dictionary = _reach[sid_s]
		if bool(rinfo.get("is_2d", false)):
			continue
		var low := XTianqiSuits._multi_low(sid)
		if low <= 0:
			continue
		var tiers_arr := XTianqiSuits._tiers(sid)
		var max_orig := int(tiers_arr[-1])
		var usable_by_et := {}
		var by_et: Dictionary = rinfo.get("by_et", {})
		for et_s in by_et:
			var et := int(et_s)
			if not et_to_slot.has(et):
				continue
			var best_part := {}
			for part in by_et[et_s]:
				var ef = part.get("eff_f", null)
				if ef == null or int(ef) > fl:
					continue
				if not _can_equip_cached(a, part, eq_cache, lv):
					continue
				var pt := int(part.get("tier", 1))
				if best_part.is_empty() or pt > int(best_part.tier):
					best_part = {"req_lv": int(part.get("req_lv", 1)), "tier": pt, "id": int(part.get("id", 0))}
			if not best_part.is_empty():
				usable_by_et[et] = best_part
		if usable_by_et.size() < low:
			continue
		var ets := usable_by_et.keys()
		ets.sort_custom(func(x, y):
			var tx := int(usable_by_et[x].tier)
			var ty := int(usable_by_et[y].tier)
			if tx != ty:
				return tx > ty
			return int(x) < int(y))
		var max_n := mini(ets.size(), max_orig)
		var sp_cfg: Dictionary = tpl_suits[sid_s]
		var try_ns := []
		if sp_cfg.has("tiers") and sp_cfg.tiers is Dictionary:
			for rk in sp_cfg.tiers:
				var ks := str(rk)
				if ks.is_valid_int():
					var r := int(ks)
					if str(r) == ks and r >= low and r <= max_n and not try_ns.has(r):
						try_ns.append(r)
		else:
			for s in [2, 3, 5]:
				if s >= low and s <= max_n and not try_ns.has(s):
					try_ns.append(s)
			if low <= max_n and not try_ns.has(low):
				try_ns.append(low)
			if max_n >= low and not try_ns.has(max_n) and XTianqiSuits._step_for(mini(max_n, max_orig)) > XTianqiSuits._step_for(mini(low, max_orig)):
				try_ns.append(max_n)
		if brand_links != 0:
			for r_alt in range(low, max_n + 1):
				if not try_ns.has(r_alt):
					try_ns.append(r_alt)
		try_ns.sort()
		for n_pick in try_ns:
			var eff_n := mini(int(n_pick), max_orig)
			var bonus_p := 1 if brand_links != 0 else 0
			if bonus_p > 0:
				eff_n = mini(eff_n + bonus_p, 5)
			for chosen_ets in _combinations(ets, int(n_pick)):
				var slots_req := {}
				var min_t := 4
				var mask := 0
				for et in chosen_ets:
					slots_req[int(et)] = int(usable_by_et[et].req_lv)
					min_t = mini(min_t, int(usable_by_et[et].tier))
					mask |= (1 << int(et))
				var atk_final_pct := 0.0
				var atk_elem_id := 0
				var atk_elem_pct := 0.0
				var def_pct := 0.0
				var step_used := 0
				if sp_cfg.has("tiers") and sp_cfg.tiers is Dictionary:
					var reached := XTianqiSuits._reached_tiers(sp_cfg.tiers, eff_n, max_orig, bonus_p)
					for ent in reached:
						var st := int(ent.step)
						var skd := str(ent.spec.get("kind", ""))
						var v := XTianqiSuits.template_value(skd, st, min_t)
						if skd == "atk_final":
							atk_final_pct = v
							step_used = maxi(step_used, st)
						elif skd == "atk_element":
							atk_elem_id = XTianqiAffixBattle.element_id(str(ent.spec.get("element", "")))
							atk_elem_pct = v
							step_used = maxi(step_used, st)
						elif skd == "def_reduce":
							def_pct = v
							step_used = maxi(step_used, st)
				else:
					var st := XTianqiSuits._step_for(eff_n)
					if st > 0:
						var skd := str(sp_cfg.get("kind", ""))
						var v := XTianqiSuits.template_value(skd, st, min_t)
						if skd == "atk_final":
							atk_final_pct = v
							step_used = st
						elif skd == "atk_element":
							atk_elem_id = XTianqiAffixBattle.element_id(str(sp_cfg.get("element", "")))
							atk_elem_pct = v
							step_used = st
						elif skd == "def_reduce":
							def_pct = v
							step_used = st
				if atk_final_pct > 0.0 or atk_elem_pct > 0.0 or def_pct > 0.0:
					out.append({
						"sid": sid,
						"name": str(rinfo.get("name", "")),
						"n": int(n_pick),
						"step": step_used,
						"tier": min_t,
						"atk_final_pct": atk_final_pct,
						"atk_elem_id": atk_elem_id,
						"atk_elem_pct": atk_elem_pct,
						"def_pct": def_pct,
						"is_atk": (atk_final_pct > 0.0 or atk_elem_pct > 0.0),
						"is_elem": (atk_elem_pct > 0.0),
						"is_def": (def_pct > 0.0),
						"slots_req": slots_req,
						"mask": mask,
					})
	return out


func _est_atk_gain(combo: Array, by_sk: Dictionary, elem_of_sk: Dictionary, tot_base: float) -> float:
	if tot_base <= 0.0 or combo.is_empty():
		return 0.0
	var add_final := 0.0
	var add_elem := {}
	for c in combo:
		add_final += float(c.atk_final_pct)
		if float(c.atk_elem_pct) > 0.0:
			var eid := int(c.atk_elem_id)
			add_elem[eid] = float(add_elem.get(eid, 0.0)) + float(c.atk_elem_pct)
	var weighted := 0.0
	for sk_id in by_sk:
		var dmg := float(by_sk[sk_id])
		var eid := int(elem_of_sk.get(sk_id, 1))
		weighted += dmg * (add_final + float(add_elem.get(eid, 0.0)))
	return weighted / tot_base


## 精确穷举最优 1 套或 2 套合法组合（栏位互斥、不同套号）。
## 因攻类模板套为同一乘区线性相加，est([c1, c2]) == est([c1]) + est([c2])；
## 按单项增益降序排序，同 mask 仅保留不同 sid 的前 2 名（严格无损最优），再上界剪枝配对。
func _pick_best_combo(cands: Array, by_sk: Dictionary, elem_of_sk: Dictionary, tot_base: float, elem_only: bool) -> Array:
	var scored := []
	for c in cands:
		if elem_only:
			if not bool(c.is_elem):
				continue
		else:
			if not bool(c.is_atk):
				continue
		var est := _est_atk_gain([c], by_sk, elem_of_sk, tot_base)
		scored.append({"c": c, "est": est})
	if scored.is_empty():
		return []
	scored.sort_custom(func(x, y):
		var dx: float = float(x.est) - float(y.est)
		if absf(dx) > 1e-9:
			return dx > 0.0
		var cx: Dictionary = x.c
		var cy: Dictionary = y.c
		if int(cx.n) != int(cy.n):
			return int(cx.n) < int(cy.n)
		if int(cx.sid) != int(cy.sid):
			return int(cx.sid) < int(cy.sid)
		return int(cx.mask) < int(cy.mask))
	var by_mask_sids := {}
	var uniq := []
	for item in scored:
		var c: Dictionary = item.c
		var m := int(c.mask)
		var sid := int(c.sid)
		var sids: Array = by_mask_sids.get(m, [])
		if sids.has(sid) or sids.size() >= 2:
			continue
		sids.append(sid)
		by_mask_sids[m] = sids
		uniq.append(item)
	var best_est: float = float(uniq[0].est)
	var best_combo: Array = [uniq[0].c]
	for i in uniq.size():
		var e1: float = float(uniq[i].est)
		if e1 * 2.0 <= best_est + 1e-9:
			break
		var c1: Dictionary = uniq[i].c
		var m1 := int(c1.mask)
		var s1 := int(c1.sid)
		for j in range(i + 1, uniq.size()):
			var e2: float = float(uniq[j].est)
			if e1 + e2 <= best_est + 1e-9:
				break
			var c2: Dictionary = uniq[j].c
			if s1 == int(c2.sid) or (m1 & int(c2.mask)) != 0:
				continue
			best_est = e1 + e2
			best_combo = [c1, c2]
			break
	return best_combo


func _pick_best_def_combo(cands: Array) -> Array:
	var pool := []
	for c in cands:
		if bool(c.is_def):
			pool.append(c)
	if pool.is_empty():
		return []
	pool.sort_custom(func(cx, cy):
		var dx: float = float(cx.def_pct) - float(cy.def_pct)
		if absf(dx) > 1e-9:
			return dx > 0.0
		if int(cx.n) != int(cy.n):
			return int(cx.n) < int(cy.n)
		if int(cx.sid) != int(cy.sid):
			return int(cx.sid) < int(cy.sid)
		return int(cx.mask) < int(cy.mask))
	var by_mask_sids := {}
	var uniq := []
	for c in pool:
		var m := int(c.mask)
		var sid := int(c.sid)
		var sids: Array = by_mask_sids.get(m, [])
		if sids.has(sid) or sids.size() >= 2:
			continue
		sids.append(sid)
		by_mask_sids[m] = sids
		uniq.append(c)
	var best_dr: float = float(uniq[0].def_pct)
	var best: Array = [uniq[0]]
	for i in uniq.size():
		var c1: Dictionary = uniq[i]
		var d1: float = float(c1.def_pct)
		var max_pair := (1.0 - (1.0 - d1 / 100.0) * (1.0 - d1 / 100.0)) * 100.0
		if max_pair <= best_dr + 1e-9:
			break
		var m1 := int(c1.mask)
		var s1 := int(c1.sid)
		for j in range(i + 1, uniq.size()):
			var c2: Dictionary = uniq[j]
			var d2: float = float(c2.def_pct)
			var dr := (1.0 - (1.0 - d1 / 100.0) * (1.0 - d2 / 100.0)) * 100.0
			if dr <= best_dr + 1e-9:
				break
			if s1 == int(c2.sid) or (m1 & int(c2.mask)) != 0:
				continue
			best_dr = dr
			best = [c1, c2]
			break
	return best


func _combo_slots_info(combo: Array) -> Array:
	var out := []
	for c in combo:
		var ks := (c.slots_req as Dictionary).keys()
		ks.sort()
		out.append({"sid": int(c.sid), "n": int(c.n), "tier": int(c.tier), "slots": ks})
	return out


func _combo_label(combo: Array) -> String:
	if combo.is_empty():
		return "无"
	var parts := []
	for c in combo:
		parts.append("%d:%s(%d件/T%d)" % [int(c.sid), str(c.name), int(c.n), int(c.tier)])
	return " + ".join(parts)


## 共享同种子无套装基线（ev0 / l0 / o0），避免 best_any 与 best_elem 重复算基线
func _measure_pair_atk(a: XActor, e0: XEnemy, logic: XBattleLogic, et_to_slot: Dictionary, base_equips: Dictionary, dmg_dedup: Array, best_any: Array, best_elem: Array, aid: int, skey: String, with_controls: bool) -> Dictionary:
	var lbl_any := _combo_label(best_any)
	var lbl_elem := _combo_label(best_elem)
	var slots_any := _combo_slots_info(best_any)
	var slots_elem := _combo_slots_info(best_elem)
	var same_combo := (lbl_any == lbl_elem and JSON.stringify(slots_any) == JSON.stringify(slots_elem))
	var any_seeds := []
	var elem_seeds := []
	var any_leg_pool := []
	var any_leg_orig := []
	var elem_leg_pool := []
	var elem_leg_orig := []

	# 先按模式批量跑，减少开关切换与 _apply_equips 次数
	var base_new := {}
	var base_pool := {}
	var base_orig := {}
	XTianqiSuits.ENABLED = true
	XTianqiSuits.TEMPLATE = true
	XTianqiSuits.ATTACK_STANDALONE = true
	XTianqiSuits.PER_TIER = true
	XTianqiLedger.SPLIT_CAPS = true
	XTianqiLedger.CAP_NINE = true
	XTianqiBrandRealm.LINKS_ENABLED = (brand_links != 0)
	_apply_equips(a, et_to_slot, base_equips, [], false)
	for sd in seeds:
		base_new[int(sd)] = float(_eval_cycle(dmg_dedup, a, e0, logic, int(sd), aid, skey).total)

	if not best_any.is_empty():
		_apply_equips(a, et_to_slot, base_equips, best_any, false)
		for sd in seeds:
			var b0 := float(base_new[int(sd)])
			var b1 := float(_eval_cycle(dmg_dedup, a, e0, logic, int(sd), aid, skey).total)
			var g := ((b1 - b0) / b0) * 100.0 if b0 > 0.0 else 0.0
			any_seeds.append({"seed": int(sd), "gain_pct": snappedf(g, 0.01), "base": snappedf(b0, 0.1), "with_suit": snappedf(b1, 0.1)})
	else:
		for sd in seeds:
			var b0 := float(base_new[int(sd)])
			any_seeds.append({"seed": int(sd), "gain_pct": 0.0, "base": snappedf(b0, 0.1), "with_suit": snappedf(b0, 0.1)})

	if same_combo:
		elem_seeds = any_seeds.duplicate(true)
	elif not best_elem.is_empty():
		_apply_equips(a, et_to_slot, base_equips, best_elem, false)
		for sd in seeds:
			var b0 := float(base_new[int(sd)])
			var b1 := float(_eval_cycle(dmg_dedup, a, e0, logic, int(sd), aid, skey).total)
			var g := ((b1 - b0) / b0) * 100.0 if b0 > 0.0 else 0.0
			elem_seeds.append({"seed": int(sd), "gain_pct": snappedf(g, 0.01), "base": snappedf(b0, 0.1), "with_suit": snappedf(b1, 0.1)})
	else:
		for sd in seeds:
			var b0 := float(base_new[int(sd)])
			elem_seeds.append({"seed": int(sd), "gain_pct": 0.0, "base": snappedf(b0, 0.1), "with_suit": snappedf(b0, 0.1)})

	if with_controls and (not best_any.is_empty() or not best_elem.is_empty()):
		# 旧规则对照 A：攻类退回旧词条池 + 旧合用顶 CAP_NINE 满池压顶
		XTianqiSuits.TEMPLATE = true
		XTianqiSuits.ATTACK_STANDALONE = false
		XTianqiLedger.SPLIT_CAPS = false
		XTianqiLedger.CAP_NINE = true
		_apply_equips(a, et_to_slot, base_equips, [], true)
		for sd in seeds:
			base_pool[int(sd)] = float(_eval_cycle(dmg_dedup, a, e0, logic, int(sd), aid, skey).total)
		if not best_any.is_empty():
			_apply_equips(a, et_to_slot, base_equips, best_any, true)
			for sd in seeds:
				var l0 := float(base_pool[int(sd)])
				var l1 := float(_eval_cycle(dmg_dedup, a, e0, logic, int(sd), aid, skey).total)
				any_leg_pool.append(snappedf(((l1 - l0) / l0) * 100.0 if l0 > 0.0 else 0.0, 0.01))
		if same_combo:
			elem_leg_pool = any_leg_pool.duplicate()
		elif not best_elem.is_empty():
			_apply_equips(a, et_to_slot, base_equips, best_elem, true)
			for sd in seeds:
				var l0 := float(base_pool[int(sd)])
				var l1 := float(_eval_cycle(dmg_dedup, a, e0, logic, int(sd), aid, skey).total)
				elem_leg_pool.append(snappedf(((l1 - l0) / l0) * 100.0 if l0 > 0.0 else 0.0, 0.01))

		# 旧规则对照 B：TEMPLATE=false 原版套装效果 + 旧合用顶 CAP_NINE 满池压顶
		XTianqiSuits.TEMPLATE = false
		_apply_equips(a, et_to_slot, base_equips, [], true)
		for sd in seeds:
			base_orig[int(sd)] = float(_eval_cycle(dmg_dedup, a, e0, logic, int(sd), aid, skey).total)
		if not best_any.is_empty():
			_apply_equips(a, et_to_slot, base_equips, best_any, true)
			for sd in seeds:
				var o0 := float(base_orig[int(sd)])
				var o1 := float(_eval_cycle(dmg_dedup, a, e0, logic, int(sd), aid, skey).total)
				any_leg_orig.append(snappedf(((o1 - o0) / o0) * 100.0 if o0 > 0.0 else 0.0, 0.01))
		if same_combo:
			elem_leg_orig = any_leg_orig.duplicate()
		elif not best_elem.is_empty():
			_apply_equips(a, et_to_slot, base_equips, best_elem, true)
			for sd in seeds:
				var o0 := float(base_orig[int(sd)])
				var o1 := float(_eval_cycle(dmg_dedup, a, e0, logic, int(sd), aid, skey).total)
				elem_leg_orig.append(snappedf(((o1 - o0) / o0) * 100.0 if o0 > 0.0 else 0.0, 0.01))

		XTianqiSuits.TEMPLATE = true
		XTianqiSuits.ATTACK_STANDALONE = true
		XTianqiLedger.SPLIT_CAPS = true

	var gs_any := any_seeds.map(func(x): return float(x.gain_pct))
	gs_any.sort()
	var gs_elem := elem_seeds.map(func(x): return float(x.gain_pct))
	gs_elem.sort()
	return {
		"any": {
			"median_gain_pct": snappedf(float(gs_any[gs_any.size() / 2]), 0.01),
			"combo_label": lbl_any,
			"combo_ids": best_any.map(func(c): return int(c.sid)),
			"combo_slots": slots_any,
			"seeds": any_seeds,
			"legacy_pool_pct": any_leg_pool,
			"legacy_orig_pct": any_leg_orig,
		},
		"elem": {
			"median_gain_pct": snappedf(float(gs_elem[gs_elem.size() / 2]), 0.01),
			"combo_label": lbl_elem,
			"combo_ids": best_elem.map(func(c): return int(c.sid)),
			"combo_slots": slots_elem,
			"seeds": elem_seeds,
			"legacy_pool_pct": elem_leg_pool,
			"legacy_orig_pct": elem_leg_orig,
		},
	}


func _measure_def(a: XActor, e0: XEnemy, logic: XBattleLogic, et_to_slot: Dictionary, base_equips: Dictionary, def_combo: Array) -> Dictionary:
	if def_combo.is_empty():
		return {"ehp_gain_pct": 0.0, "combo_label": "无"}
	XTianqiSuits.ENABLED = true
	XTianqiSuits.TEMPLATE = true
	XTianqiSuits.ATTACK_STANDALONE = true
	XTianqiSuits.PER_TIER = true
	XTianqiLedger.SPLIT_CAPS = true
	_apply_equips(a, et_to_slot, base_equips, [], false)
	var d0 := float(XDamage.calculate(XDB.rec("Skills", 1), e0, a, {"tianqi_logic": logic, "variance": false, "critical": false}).settled)
	_apply_equips(a, et_to_slot, base_equips, def_combo, false)
	var d1 := float(XDamage.calculate(XDB.rec("Skills", 1), e0, a, {"tianqi_logic": logic, "variance": false, "critical": false}).settled)
	var ehp_g := (d0 / maxf(1.0, d1) - 1.0) * 100.0 if d0 > 0.0 else 0.0
	return {
		"ehp_gain_pct": snappedf(ehp_g, 0.01),
		"dmg_reduce_pct": snappedf((1.0 - d1 / maxf(1.0, d0)) * 100.0, 0.01) if d0 > 0.0 else 0.0,
		"combo_label": _combo_label(def_combo),
		"combo_ids": def_combo.map(func(c): return int(c.sid)),
		"combo_slots": _combo_slots_info(def_combo),
	}


func _measure_one(aid: int, form_key := "") -> Dictionary:
	var role := _actor_role(aid)
	var tier_cls := _actor_tier(aid)
	var aname := str(XDB.rec("Actors", aid).get("name", ""))
	if aname == "":
		aname = str((_base_line.get(str(aid), {}) as Dictionary).get("name", "角色" + str(aid)))
	var seg_rows := {}

	for seg in SEGMENTS:
		var skey: String = seg.key
		var env := _build_actor_env(aid, seg)
		var a: XActor = env.a
		var e0: XEnemy = env.e
		var logic: XBattleLogic = env.logic
		var et_to_slot: Dictionary = env.et_to_slot
		var base_equips: Dictionary = env.base_equips

		var raw_dmg := _collect_cycle_skills(aid, a, form_key)
		XTianqiSuits.ENABLED = true
		XTianqiSuits.TEMPLATE = true
		XTianqiSuits.ATTACK_STANDALONE = true
		XTianqiSuits.PER_TIER = true
		XTianqiLedger.SPLIT_CAPS = true
		XTianqiBrandRealm.LINKS_ENABLED = (brand_links != 0)
		var pre_d := _eval_cycle(raw_dmg, a, e0, logic, int(seeds[0]), aid, skey)
		var dmg_dedup := _dedup_by_variant(raw_dmg, pre_d.by_skill)
		if dmg_dedup.is_empty():
			var sk1 := XDB.rec("Skills", 1)
			if not sk1.is_empty():
				dmg_dedup = [sk1]
				pre_d = _eval_cycle(dmg_dedup, a, e0, logic, int(seeds[0]), aid, skey)

		var pre_tot := 0.0
		var dedup_by_sk := {}
		var dedup_elem := {}
		for sk in dmg_dedup:
			var sid_k := int(sk.id)
			var dv := float(pre_d.by_skill.get(sid_k, 0.0))
			pre_tot += dv
			dedup_by_sk[sid_k] = dv
			dedup_elem[sid_k] = int(pre_d.elem_of_sk.get(sid_k, 1))

		var elem_dmg := {}
		for sk_id in dedup_by_sk:
			var eid := int(dedup_elem[sk_id])
			elem_dmg[eid] = float(elem_dmg.get(eid, 0.0)) + float(dedup_by_sk[sk_id])
		var dom_eid := 1
		var dom_share := 0.0
		if pre_tot > 0.0:
			for eid in elem_dmg:
				var sh := float(elem_dmg[eid]) / pre_tot
				if sh > dom_share:
					dom_share = sh
					dom_eid = int(eid)

		var cands := _reachable_suits_for(a, seg, et_to_slot)
		var best_any := _pick_best_combo(cands, dedup_by_sk, dedup_elem, pre_tot, false)
		var best_elem := _pick_best_combo(cands, dedup_by_sk, dedup_elem, pre_tot, true)
		var best_def := _pick_best_def_combo(cands)

		var do_ctrl := (skey == "seg5" or skey == "grad")
		var pair_res := _measure_pair_atk(a, e0, logic, et_to_slot, base_equips, dmg_dedup, best_any, best_elem, aid, skey, do_ctrl)
		var res_any: Dictionary = pair_res.any
		var res_elem: Dictionary = pair_res.elem
		var res_def := _measure_def(a, e0, logic, et_to_slot, base_equips, best_def) if (role == "坦克" or float(res_any.median_gain_pct) < 8.0) else {}

		var grad_open := bool(seg.grad_open)
		var any_med := float(res_any.median_gain_pct)
		var elem_med := float(res_elem.median_gain_pct)
		var status_any := "过线" if any_med >= 8.0 else (("这一层还没开放" if best_any.is_empty() else "过渡段（只验逐档变大）") if not grad_open else "已开放但没有合格配法")
		var status_elem := "过线" if elem_med >= 8.0 else (("这一层还没开放" if best_elem.is_empty() else "过渡段（只验逐档变大）") if not grad_open else "已开放但没有合格配法")

		seg_rows[skey] = {
			"status": status_any,
			"status_elem": status_elem,
			"grad_open": grad_open,
			"moves": dmg_dedup.size(),
			"dom_elem": dom_eid,
			"dom_share": snappedf(dom_share * 100.0, 0.1),
			"cand_suits": cands.size(),
			"atk_any": res_any,
			"atk_elem": res_elem,
			"def": res_def,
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
	var t0 := Time.get_ticks_msec()
	XMessageBox.auto = true
	var saved_deck := XTianqiElements.DECK
	XTianqiElements.DECK = false
	var ids := _actor_ids()
	var rows := []
	var done := 0
	for aid in ids:
		var id := int(aid)
		if id == 176:
			for fk in ["arm", "support", "body"]:
				rows.append(_measure_one(id, fk))
			rows.append(_measure_one(id, ""))
		else:
			rows.append(_measure_one(id, ""))
		done += 1
		if done % 20 == 0 or done == ids.size():
			print("T679_PROGRESS|%d/%d|elapsed=%.2fs" % [done, ids.size(), float(Time.get_ticks_msec() - t0) / 1000.0])
	var summary := {}
	for skey in ["seg1", "seg2", "seg3", "seg4", "seg5", "grad"]:
		var pass_any := 0
		var pass_elem := 0
		var fail_any := []
		var fail_elem := []
		for r in rows:
			if int(r.actor_id) == 176 and str(r.form) != "arm":
				continue
			var sr: Dictionary = r.segments[skey]
			if str(sr.status) == "过线":
				pass_any += 1
			elif str(sr.status) == "已开放但没有合格配法":
				fail_any.append({"actor_id": r.actor_id, "name": r.name, "role": r.role, "med": sr.atk_any.median_gain_pct, "combo": sr.atk_any.combo_label, "dom_elem": sr.dom_elem, "dom_share": sr.dom_share})
			if str(sr.status_elem) == "过线":
				pass_elem += 1
			elif str(sr.status_elem) == "已开放但没有合格配法":
				fail_elem.append({"actor_id": r.actor_id, "name": r.name, "role": r.role, "med": sr.atk_elem.median_gain_pct, "combo": sr.atk_elem.combo_label, "dom_elem": sr.dom_elem, "dom_share": sr.dom_share})
		summary[skey] = {
			"pass_any": pass_any,
			"fail_any_cnt": fail_any.size(),
			"pass_elem": pass_elem,
			"fail_elem_cnt": fail_elem.size(),
			"fail_any": fail_any,
			"fail_elem": fail_elem,
		}
	var elapsed_s := snappedf(float(Time.get_ticks_msec() - t0) / 1000.0, 0.01)
	var out := {
		"actors_arg": actors_arg,
		"seeds": seeds,
		"brand_links": brand_links,
		"elapsed_sec": elapsed_s,
		"count": rows.size(),
		"summary": summary,
		"rows": rows,
	}
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(out, " "))
	print("T679_SUMMARY=" + JSON.stringify({
		"elapsed_sec": elapsed_s,
		"count": rows.size(),
		"seg5_pass_any": summary.seg5.pass_any,
		"seg5_fail_any": summary.seg5.fail_any_cnt,
		"seg5_pass_elem": summary.seg5.pass_elem,
		"seg5_fail_elem": summary.seg5.fail_elem_cnt,
		"grad_pass_any": summary.grad.pass_any,
		"grad_fail_any": summary.grad.fail_any_cnt,
		"grad_pass_elem": summary.grad.pass_elem,
		"grad_fail_elem": summary.grad.fail_elem_cnt,
	}))
	XTianqiElements.DECK = saved_deck
	XState.current = null
	get_tree().quit.call_deferred(0)
