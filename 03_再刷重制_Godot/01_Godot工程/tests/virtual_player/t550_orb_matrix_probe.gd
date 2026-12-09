extends Node
## 【小A·T550】天启篇宝珠（2G，T518 续）全 158 角色 × 6 层段 × 3 种子矩阵探针（预算稿 v0.17 六.5／九.5／九.6＋D290＋事项 81）。
## 只读游戏规则与数据表，不修改正式数据与掉落逻辑。不是专项（不在 tests/ 顶层，检查.sh 不跑）。
## 必带 --audio-driver Dummy 与临时 HOME，继承 T689 VP_TEST_MODE 护栏。
##
## 用法：
##   03_再刷重制_Godot/07_开发环境/godot --headless --audio-driver Dummy --path 03_再刷重制_Godot/01_Godot工程 \
##     -s res://tests/test_main_loop.gd res://tests/virtual_player/t550_orb_matrix_probe.tscn -- \
##     [--actors=sample|all|1,2,95,...] [--seeds=1,2,3] [--out=<json>]

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const SAMPLE_ACTORS := [1, 2, 3, 12, 18, 22, 55, 93, 95, 167, 168, 176, 178, 180, 181, 182]

# 1～30 层进度标尺 v0.2 五分段 ＋ 31～36 毕业档；宝珠最高可达阶严格对齐 CodexOrbs.bands（T673 核同值）
const SEGMENTS := [
	{"key": "seg1", "name": "段一(1~5层)",   "floor": 5,  "lv": 15, "req_lv": 15, "orb_rank": 2, "aff_tier": 1, "wpn_amp": 0.15, "def_pass": 0.88, "grad_open": false, "has_crown": false},
	{"key": "seg2", "name": "段二(6~11层)",  "floor": 11, "lv": 30, "req_lv": 30, "orb_rank": 3, "aff_tier": 1, "wpn_amp": 0.25, "def_pass": 0.82, "grad_open": false, "has_crown": false},
	{"key": "seg3", "name": "段三(12~18层)", "floor": 18, "lv": 48, "req_lv": 48, "orb_rank": 4, "aff_tier": 2, "wpn_amp": 0.35, "def_pass": 0.75, "grad_open": false, "has_crown": false},
	{"key": "seg4", "name": "段四(19~25层)", "floor": 25, "lv": 65, "req_lv": 65, "orb_rank": 5, "aff_tier": 3, "wpn_amp": 0.45, "def_pass": 0.68, "grad_open": true,  "has_crown": true},
	{"key": "seg5", "name": "段五(26~30层)", "floor": 30, "lv": 75, "req_lv": 75, "orb_rank": 5, "aff_tier": 4, "wpn_amp": 0.50, "def_pass": 0.60, "grad_open": true,  "has_crown": true},
	{"key": "grad", "name": "毕业(31~36层)", "floor": 36, "lv": 80, "req_lv": 75, "orb_rank": 5, "aff_tier": 4, "wpn_amp": 0.50, "def_pass": 0.60, "grad_open": true,  "has_crown": true},
]

# 元素号 -> 宝珠族索引（XOrbs.config().families）
const ELEM_TO_FAM := {
	1: 0,   # 物理 -> 锋刃
	2: 1,   # 火焰 -> 烈焰
	3: 2,   # 寒冰 -> 寒霜
	4: 3,   # 大地 -> 厚土
	5: 4,   # 雷电 -> 雷霆
	6: 5,   # 自然 -> 青木
	7: 6,   # 奥术 -> 秘法
	8: 7,   # 神圣 -> 曜光
	9: 8,   # 黑暗 -> 幽影
	10: 9,  # 治疗 -> 春泽
	14: 16, # 水系 -> 沧澜（T518 新增 3301~3305）
	15: 17, # 风系 -> 啸风（T518 新增 3306~3310）
}

# 纯属性／功能族（无元素增幅）
const ATTR_FAMS := [14, 15, 10, 11, 12, 13] # 鹰眼、灵慧、玄甲、长生、藏气、流风
const WEAPON_FAMS := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 14, 15, 16, 17]
const ARMOR_FAMS := [10, 11, 12, 13]

const TUSU_FORMS := {
	"arm":     [10315, 10314, 10312, 10318, 10313, 10317],
	"support": [10323, 10319],
	"body":    [10324, 10325],
}

var actors_arg := "sample"
var seeds: Array = [1, 2, 3]
var segments_filter: Array = []
var out_path := ""
var _variant_re: RegEx = null
var _base_line := {}
var _six_dim := {}
var _shared_state: XState = null
var _shared_logic: XBattleLogic = null
var _weapon_by_wt := {}
var _armor_by_et_at := {}
var _blank_armors := {}
var _affix_elem_keys := []
var _orig_sets := []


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
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t550_orb_matrix_probe"):
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actors="):
			actors_arg = a.substr(9)
		elif a.begins_with("--seeds="):
			seeds = Array(a.substr(8).split(",")).map(func(x): return int(x))
		elif a.begins_with("--segments="):
			segments_filter = []
			for sp in a.substr(11).split(","):
				var sk := sp.strip_edges()
				if sk != "":
					segments_filter.append(sk)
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
		if r is Dictionary and str(r.get("name", "")) != "" and float((r.get("params", [0, 0, 0]) as Array)[2]) > 0.0:
			var wt := int(r.get("wtypeId", 0))
			if wt > 0 and not _weapon_by_wt.has(wt):
				_weapon_by_wt[wt] = int(r.id)
	for r in XDB.table("Armors"):
		if r is Dictionary and str(r.get("name", "")) != "":
			var et := int(r.get("etypeId", 0))
			var at := int(r.get("atypeId", 0))
			if et >= 2 and et <= 17 and at >= 0:
				var k := "%d:%d" % [et, at]
				if not _armor_by_et_at.has(k):
					_armor_by_et_at[k] = int(r.id)
	for el in XTianqiAffixTable.data().get("elements", []):
		if el is Dictionary and str(el.get("key", "")) != "":
			_affix_elem_keys.append(str(el.key))
	print("T550_PROBE|actors=%s|seeds=%s|affix_elems=%d" % [actors_arg, str(seeds), _affix_elem_keys.size()])
	_run.call_deferred()


func _actor_ids() -> Array:
	if actors_arg == "sample":
		return SAMPLE_ACTORS.duplicate()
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
	if aid == XCat.ACTOR:
		return XCat.STARTER_SWORD  # 178 哈基米必须持剑（wtype 2）以触发持剑翻倍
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


func _skill_hits(sk: Dictionary, a: XActor = null) -> int:
	var sid := int(sk.get("id", 0))
	var extra_yomi := XYomiJingliu.tq_extra_hits(a) if (a != null and XYomiJingliu.yomi(a) and XYomiJingliu.yomi_skill(sid)) else 0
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
			return n + extra_yomi
	var rep := maxi(1, int(sk.get("repeats", 1)))
	var ta = sk.get("targetAction", [])
	if ta is Array and not (ta as Array).is_empty():
		var ae := 0
		for line in ta:
			if str(line).to_lower().strip_edges().begins_with("action effect"):
				ae += 1
		if ae > 0:
			return ae * rep + extra_yomi
	return rep + extra_yomi


func _ensure_shared() -> void:
	if _shared_state == null:
		_shared_state = Kit.new_game("lianyu")
		XState.current = _shared_state
		_shared_logic = XBattleLogic.new()
		_shared_logic.setup(2, _shared_state, XBattleRandom.create("t550_base_dummy"))
		XGear.force_roll = 0.5
		for et in [2, 3, 4, 5, 6, 7, 8, 9, 10, 13]:
			var aid_base := 0
			for at in [0, 5, 1, 2, 3, 4, 6, 7, 8, 9, 10, 11, 12, 13]:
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
				ga["yep"] = {}
				ga["tianqi_affixes"] = []
				ga["_tq_ea_view"] = true
				_blank_armors[et] = ga
		XGear.force_roll = -1.0
		_orig_sets = (XOrbs.config().get("sets", []) as Array).duplicate(true)


func _set_resonance_enabled(enabled: bool) -> void:
	var cfg := XOrbs.config()
	if enabled:
		cfg["sets"] = _orig_sets.duplicate(true)
	else:
		cfg["sets"] = []


func _orb_item_id(fam: int, rank: int) -> int:
	var cfg := XOrbs.config()
	return int(cfg.families[fam].ids[clampi(rank, 1, 5) - 1])


func _make_sockets(eq: Dictionary, is_weapon_sock: bool, count: int) -> void:
	var stype := XOrbs.WEAPON_TYPE if is_weapon_sock else XOrbs.ARMOR_TYPE
	var slots := []
	var enable := []
	var held := []
	for _i in count:
		slots.append(stype)
		enable.append(true)
		held.append(XOrbs.NONE)
	eq["augmentSlots"] = slots
	eq["augmentSlotEnable"] = enable
	eq["augmentSlotItems"] = held


func _aff_val(key: String, tier: int, grade: String) -> int:
	var v = XTianqiAffixTable.value(key, tier, grade)
	return int(v) if v != null else 0


## 构建某角色在某层段、某配置（"opt" 极品最优配 / "bench" 基准 80%）的无宝珠基础装备集
func _build_env(aid: int, seg: Dictionary, mode: String) -> Dictionary:
	_ensure_shared()
	var s := _shared_state
	XState.current = s
	s.party = [aid]
	var a: XActor = s.actor(aid)
	a.change_level(int(seg.lv))
	if aid == XCat.ACTOR:
		if not a.skill_ids.has(XCat.SKILL_SWORD):
			a.learn_skill(XCat.SKILL_SWORD)
		if not a.skill_ids.has(XCat.SKILL_SPEED):
			a.learn_skill(XCat.SKILL_SPEED)
	var slots := a.equip_slots()
	for i in a.equips.size():
		a.equips[i] = null
	var et_to_slot := {}
	var weapon_slots := []
	var armor_slots := []
	var has_dw := false
	for i in slots.size():
		var et := int(slots[i])
		if i == 0 and et == 1:
			et_to_slot[1] = i
			weapon_slots.append(i)
		elif i == 1 and (et == 2 or et == 1):
			et_to_slot[2] = i
			weapon_slots.append(i)
			if et == 1:
				has_dw = true
		elif et == XTianqiGear.ARTIFACT and not et_to_slot.has(17):
			et_to_slot[17] = i
		elif et in [3, 4, 5, 6, 7, 8, 9, 10, 13] and not et_to_slot.has(et):
			et_to_slot[et] = i

	var wid := _pick_weapon_id(aid, a)
	var is_bench := (mode == "bench")
	var aff_tier := 3 if is_bench else int(seg.aff_tier)
	var aff_grade := "fine" if is_bench else "perfect"
	var wpn_amp := 0.35 if is_bench else float(seg.wpn_amp)

	XGear.force_roll = 0.5
	var base_equips := {}  # slot_idx -> dict
	if et_to_slot.has(1):
		var gw := XGear.create("weapon", wid, s)
		gw["instanceId"] = "t550_w1_%d_%s_%s" % [aid, seg.key, mode]
		gw["meta"] = (gw.get("meta", {}) as Dictionary).duplicate()
		gw["meta"]["req_level"] = str(int(seg.req_lv))
		gw["equipment"] = {"suits": [], "requirements": {}}
		gw["note"] = ""
		# 保留武器原生攻击属性特性（code 31），否则 elementId == -1 的「跟随普攻属性」技能会错退化为无属性 0
		var atk_elem_traits := []
		for tr in gw.get("traits", []):
			if tr is Dictionary and int(tr.get("code", 0)) == 31:
				atk_elem_traits.append(tr)
		if atk_elem_traits.is_empty():
			atk_elem_traits.append({"code": 31.0, "dataId": 1.0, "value": 1.0})
		gw["traits"] = atk_elem_traits
		gw["_tq_ea_view"] = true
		# T451 武器本层元素增幅（全系，进 equip 桶；同时在 ctrl_old 下占满 nine_cap.element=0.30）
		var w_amp := {}
		for ek in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 14, 15]:
			w_amp[str(ek)] = wpn_amp
		gw["yep"] = {"elementAmplify": w_amp}
		var w_affs := []
		var v_fd := _aff_val("final_damage", aff_tier, aff_grade)
		if v_fd > 0:
			w_affs.append({"key": "final_damage", "tier": aff_tier, "grade": aff_grade, "value": v_fd, "extra": {}})
		var v_sd := _aff_val("skill_damage", aff_tier, aff_grade)
		if v_sd > 0:
			w_affs.append({"key": "skill_damage", "tier": aff_tier, "grade": aff_grade, "value": v_sd, "extra": {}})
		gw["tianqi_affixes"] = w_affs
		_make_sockets(gw, true, 3)
		base_equips[int(et_to_slot[1])] = gw

	if et_to_slot.has(2):
		var sl2 := int(et_to_slot[2])
		var g2: Dictionary
		if has_dw:
			g2 = XGear.create("weapon", wid, s)
			g2["params"] = [0, 0, 0, 0, 0, 0, 0, 0]
		else:
			g2 = (_blank_armors[2] as Dictionary).duplicate(true)
		g2["instanceId"] = "t550_w2_%d_%s_%s" % [aid, seg.key, mode]
		g2["meta"] = {"req_level": str(int(seg.req_lv))}
		g2["equipment"] = {"suits": [], "requirements": {}}
		g2["note"] = ""
		g2["traits"] = []
		g2["yep"] = {}
		g2["_tq_ea_view"] = true
		g2["tianqi_affixes"] = []
		_make_sockets(g2, true, 3)
		base_equips[sl2] = g2

	# 神器栏（etype 17）：先测成长神器 7940/7900 合法性，若角色无 atype 12（如 93 炭治郎）回退 5198 纪念神器并标 art_fallback
	var art_fallback := false
	var art_ok := false
	if et_to_slot.has(17):
		var sl17 := int(et_to_slot[17])
		var cand_art := 7940 if bool(seg.has_crown) else 7900
		var probe_art := XGear.create("armor", cand_art, s)
		if a.can_equip(probe_art):
			art_ok = true
		else:
			var alt := XGear.create("armor", 5198, s)
			if a.can_equip(alt):
				probe_art = alt
				art_ok = true
				art_fallback = true
		if art_ok:
			probe_art["instanceId"] = "t550_art_%d_%s_%s" % [aid, seg.key, mode]
			probe_art["equipment"] = {"suits": [], "requirements": {}}
			probe_art["note"] = ""
			probe_art["params"] = [0, 0, 0, 0, 0, 0, 0, 0]
			probe_art["yep"] = {}
			probe_art["_tq_ea_view"] = true
			probe_art["tianqi_affixes"] = []
			var crown_traits := []
			if bool(seg.has_crown) and not art_fallback:
				# 满阶 "头顶" 八项全属性 +30%（基准 80% 为 +24%），进 hubris 桶；ctrl_old 下吃满 nine_cap.param=0.30
				var c_val := 1.24 if is_bench else 1.30
				for pi in 8:
					crown_traits.append({"code": 21.0, "dataId": float(pi), "value": c_val})
			probe_art["traits"] = crown_traits
			_make_sockets(probe_art, true, 3)
			base_equips[sl17] = probe_art
			weapon_slots.append(sl17)

	# 常规防具与法宝（etype 3..10, 13）：防具孔各 2 孔
	for et in [3, 4, 5, 6, 7, 8, 9, 10, 13]:
		if not et_to_slot.has(et) or not _blank_armors.has(et):
			continue
		var sl := int(et_to_slot[et])
		var ga: Dictionary = (_blank_armors[et] as Dictionary).duplicate(true)
		ga["instanceId"] = "t550_a%d_%d_%s_%s" % [et, aid, seg.key, mode]
		ga["meta"] = {"req_level": str(int(seg.req_lv))}
		ga["yep"] = {}
		ga["tianqi_affixes"] = []
		if et == 3:
			if not is_bench:
				var v_cd := _aff_val("crit_damage", aff_tier, aff_grade)
				if v_cd > 0:
					ga["tianqi_affixes"] = [
						{"key": "crit_damage", "tier": aff_tier, "grade": aff_grade, "value": v_cd, "extra": {}},
					]
		elif et == 4:
			var stat_affs := []
			var rep_n := 1 if is_bench else 2
			for skey in ["atk", "mat", "mhp", "def", "mdf", "agi", "mmp"]:
				var sv := _aff_val(skey, aff_tier, aff_grade) * rep_n
				if sv > 0:
					stat_affs.append({"key": skey, "tier": aff_tier, "grade": aff_grade, "value": sv, "extra": {}})
			ga["tianqi_affixes"] = stat_affs
		elif et == 5:
			# 元素随机词条（opt 3 条四阶极品 = +66%，bench 1 条三阶上品；合并同系条目免重复 fold，数值逐分等价）
			var e_affs := []
			var e_rep := 1 if is_bench else 3
			var ev := _aff_val("element_damage", aff_tier, aff_grade) * e_rep
			if ev > 0:
				for ek in _affix_elem_keys:
					e_affs.append({"key": "element_damage", "tier": aff_tier, "grade": aff_grade, "value": ev, "extra": {"element": ek}})
			ga["tianqi_affixes"] = e_affs
		elif et == 13:
			# 系别法宝 +10%（标成 4543 系别法宝或通过 yep 补 +10%，为了分清 fabao 桶直接挂 yep 并免受 equip 限额）
			var f_amp := {}
			for ek in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 14, 15]:
				f_amp[str(ek)] = 0.10
			ga["yep"] = {"elementAmplify": f_amp}
		_make_sockets(ga, false, 2)
		base_equips[sl] = ga
		armor_slots.append(sl)
	XGear.force_roll = -1.0

	_apply_orbs(a, s, base_equips, weapon_slots, armor_slots, [], int(seg.orb_rank))
	var logic := _shared_logic
	logic.actors = [a]
	var e0: XEnemy = logic.enemies[0]
	e0.mhp = 100000000
	e0.hp = 100000000
	# 按预算稿七.4：防御通过率从 1 层 ~90% 平滑降到 30 层 ~60%，根据本角色无宝珠主攻属性反推目标物防／魔防
	var pass_p := float(seg.def_pass)
	var def_ratio := (1.0 - pass_p) / maxf(0.1, pass_p)
	var base_atk := maxf(100.0, float(a.atk))
	var base_mat := maxf(100.0, float(a.mat))
	var base_main := maxf(maxf(base_atk, base_mat), maxf(float(a.def), maxf(float(a.mdf), float(a.agi))))
	e0.added_params = {}
	e0.param_mark_dirty()
	var target_def := int(roundf(base_main * def_ratio))
	var raw_def := float(e0.param(3))
	var raw_mdf := float(e0.param(5))
	# 直接通过 add_param 调整敌方物防、魔防，保证在无宝珠时 defense_rate ≈ def_pass
	if absf(float(target_def) - raw_def) > 1.0:
		e0.add_param(3, float(target_def) - raw_def)
	if absf(float(target_def) - raw_mdf) > 1.0:
		e0.add_param(5, float(target_def) - raw_mdf)
	return {
		"s": s, "a": a, "e": e0, "logic": logic,
		"base_equips": base_equips,
		"weapon_slots": weapon_slots,
		"armor_slots": armor_slots,
		"art_fallback": art_fallback,
		"weapon_slot_count": weapon_slots.size(),
	}


## 按合法规则（XOrbs.apply）将指定宝珠族列表（[{fam, count}]）镶进对应孔位。
## 先在装备副本上镶完再赋回 a.equips，避免每次 XOrbs.apply 触发冗余 mhp/mmp 全量重算（结果与逐件在身镶完全一致）。
func _apply_orbs(a: XActor, s: XState, base_equips: Dictionary, weapon_slots: Array, armor_slots: Array, plan: Array, rank: int, prebuilt_armors: Dictionary = {}) -> Dictionary:
	var staged := {}
	for sl in base_equips:
		var isl := int(sl)
		if prebuilt_armors.has(isl):
			staged[isl] = (prebuilt_armors[isl] as Dictionary).duplicate(true)
		else:
			staged[isl] = (base_equips[sl] as Dictionary).duplicate(true)
	var w_next := {}
	for sl in weapon_slots:
		w_next[int(sl)] = 0
	var a_next := {}
	for sl in armor_slots:
		a_next[int(sl)] = 0
	var inlaid := []
	for item in plan:
		var fam := int(item.fam)
		var is_w := WEAPON_FAMS.has(fam)
		if not is_w and not prebuilt_armors.is_empty():
			inlaid.append({"fam": fam, "name": str(XOrbs.config().families[fam].name), "rank": rank, "count": mini(int(item.count), armor_slots.size())})
			continue
		var want := int(item.count)
		var gem_id := _orb_item_id(fam, rank)
		var gem := XDB.rec("Items", gem_id)
		var slot_list: Array = weapon_slots if is_w else armor_slots
		var next_map: Dictionary = w_next if is_w else a_next
		var placed := 0
		for sl in slot_list:
			if placed >= want:
				break
			var eq: Dictionary = staged[int(sl)]
			var sk := int(next_map[int(sl)])
			if sk >= (eq.get("augmentSlots", []) as Array).size():
				continue
			if not XOrbs.can_attach(eq, gem, sk):
				continue
			s.gain_item(gem_id, 1)
			var err := XOrbs.apply(eq, gem, sk, s)
			if err == "":
				next_map[int(sl)] = sk + 1
				placed += 1
		if placed > 0:
			inlaid.append({"fam": fam, "name": str(XOrbs.config().families[fam].name), "rank": rank, "count": placed})
	for i in a.equips.size():
		a.equips[i] = null
	for sl in staged:
		a.equips[int(sl)] = staged[int(sl)]
	XActor.read_touch()
	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()
	a.recover_all()
	return {"inlaid": inlaid}


## 预镶全防具 4 族（10 玄甲、11 长生、12 藏气、13 流风各 3 颗），在同角色同层段的武器子集穷举中复用
func _prebuild_full_armors(s: XState, base_equips: Dictionary, armor_slots: Array, rank: int) -> Dictionary:
	var staged := {}
	var a_next := {}
	for sl in armor_slots:
		var isl := int(sl)
		staged[isl] = (base_equips[isl] as Dictionary).duplicate(true)
		a_next[isl] = 0
	for fam in ARMOR_FAMS:
		var gem_id := _orb_item_id(int(fam), rank)
		var gem := XDB.rec("Items", gem_id)
		var placed := 0
		for sl in armor_slots:
			if placed >= 3:
				break
			var isl := int(sl)
			var eq: Dictionary = staged[isl]
			var sk := int(a_next[isl])
			if sk >= (eq.get("augmentSlots", []) as Array).size():
				continue
			if not XOrbs.can_attach(eq, gem, sk):
				continue
			s.gain_item(gem_id, 1)
			if XOrbs.apply(eq, gem, sk, s) == "":
				a_next[isl] = sk + 1
				placed += 1
	return staged


## 评估一个技能循环（同种子 CRN 耦合流；同时返回非暴击总伤、含暴击期望总伤、逐招与元素池）
## crit_ratios 非空时（用于候选搜索阶段）用基线实测的逐招暴击倍率折算暴击期望，省去重复 critical:true 调用；终算 3 种子一律传 {} 真算暴击。
func _eval_cycle(skills: Array, a: XActor, target: XBattler, logic: XBattleLogic, sd: int, aid: int, seg_key: String, crit_ratios: Dictionary = {}) -> Dictionary:
	var seed_hex := "%016x" % (int(sd) * 1000003 + aid * 997 + seg_key.hash())
	var saved_gojo := XGojo.ai_preview
	if aid == 180:
		XGojo.add_marks(null, a, 3, 3)
		XGojo.ai_preview = true
	XActor.read_begin()
	var cri := clampf(float(a.cri), 0.0, 1.0)
	var tot_nc := 0.0
	var tot_exp := 0.0
	var by_sk := {}
	var elem_of_sk := {}
	var elem_pool_of_sk := {}
	var measured_crit_ratios := {}

	seed(int(sd) * 100003 + aid * 31)
	var rand_nc := XBattleRandom.create(seed_hex)
	rand_nc.rule = CoupledStream.from_seed(seed_hex)
	var use_fast := not crit_ratios.is_empty()
	var rand_cr: XBattleRandom = null
	if not use_fast:
		seed(int(sd) * 100003 + aid * 31)
		rand_cr = XBattleRandom.create(seed_hex)
		rand_cr.rule = CoupledStream.from_seed(seed_hex)

	for sk in skills:
		var sid := int(sk.id)
		var hits := _skill_hits(sk, a)
		logic.random = rand_nc
		var res_nc := XDamage.calculate(sk, a, target, {"tianqi_logic": logic, "variance": true, "random": rand_nc.rule, "critical": false})
		var v_nc := maxf(0.0, float(res_nc.settled)) * float(hits)
		var v_exp := v_nc
		var can_crit := bool((sk.get("damage", {}) as Dictionary).get("critical", false))
		if use_fast:
			var cm := float(crit_ratios.get(sid, 1.0))
			if can_crit and cri > 0.0 and cm > 1.0:
				v_exp = v_nc * (1.0 + cri * (cm - 1.0))
		elif can_crit and cri > 0.0:
			logic.random = rand_cr
			var res_cr := XDamage.calculate(sk, a, target, {"tianqi_logic": logic, "variance": true, "random": rand_cr.rule, "critical": true})
			var v_cr := maxf(0.0, float(res_cr.settled)) * float(hits)
			v_exp = (1.0 - cri) * v_nc + cri * v_cr
			measured_crit_ratios[sid] = (v_cr / v_nc) if v_nc > 0.0 else 1.0
		else:
			rand_cr.rule.next_float("sync", "")
			measured_crit_ratios[sid] = 1.0
		tot_nc += v_nc
		tot_exp += v_exp
		by_sk[sid] = v_nc
		var row: Dictionary = res_nc.get("breakdown", {}).get("row", {})
		var eid := int(row.get("element", 0))
		if XDamage.conversion_id(sk, a) != 0:
			var origs := XDamage.original_elements(sk, a)
			if not origs.is_empty() and int(origs[0]) > 0:
				eid = int(origs[0])
		elem_of_sk[sid] = eid
		elem_pool_of_sk[sid] = float((row.get("pools", {}) as Dictionary).get("element", 1.0))
	XActor.read_end()
	if aid == 180:
		XGojo.ai_preview = saved_gojo
	return {
		"tot_nc": tot_nc, "tot_exp": tot_exp, "cri": cri,
		"by_skill": by_sk, "elem_of_sk": elem_of_sk, "elem_pool": elem_pool_of_sk,
		"crit_ratios": measured_crit_ratios,
	}


func _eval_heal_cycle(heal_skills: Array, a: XActor, logic: XBattleLogic, sd: int, aid: int, seg_key: String) -> float:
	if heal_skills.is_empty():
		return 0.0
	var seed_hex := "%016x" % (int(sd) * 100003 + aid * 997 + seg_key.hash() + 77)
	var rand := XBattleRandom.create(seed_hex)
	rand.rule = CoupledStream.from_seed(seed_hex)
	logic.random = rand
	var tot := 0.0
	for sk in heal_skills:
		var hits := _skill_hits(sk, a)
		var res := XDamage.calculate(sk, a, a, {"tianqi_logic": logic, "variance": true, "random": rand.rule, "critical": false})
		tot += absf(float(res.settled)) * float(hits)
	return tot


func _median(arr: Array) -> float:
	if arr.is_empty():
		return 0.0
	var s := arr.duplicate()
	s.sort()
	var n := s.size()
	if n % 2 == 1:
		return float(s[n / 2])
	return (float(s[n / 2 - 1]) + float(s[n / 2])) * 0.5


func _measure_plan_vs_base(base_runs: Array, skills: Array, env: Dictionary, plan: Array, rank: int, aid: int, seg_key: String, cap_nine: bool, with_res: bool, prebuilt_armors: Dictionary = {}) -> Dictionary:
	var saved_cap := XTianqiLedger.CAP_NINE
	XTianqiLedger.CAP_NINE = cap_nine
	_set_resonance_enabled(with_res)
	var info := _apply_orbs(env.a, env.s, env.base_equips, env.weapon_slots, env.armor_slots, plan, rank, prebuilt_armors)
	var res_set_name := ""
	var res_set_pct := 0.0
	if with_res:
		var gs := XOrbs.general_set((env.a as XActor).equips)
		if not gs.is_empty():
			res_set_name = str(gs.get("name", ""))
			res_set_pct = float(gs.get("general", 0.0))
	var nc_gains := []
	var exp_gains := []
	var amp_gains := []
	var cri_after := 0.0
	XActor.read_begin()
	for si in seeds.size():
		var sd := int(seeds[si])
		var b: Dictionary = base_runs[si]
		var r := _eval_cycle(skills, env.a, env.e, env.logic, sd, aid, seg_key)
		cri_after = float(r.cri)
		var g_nc := ((float(r.tot_nc) / float(b.tot_nc)) - 1.0) * 100.0 if float(b.tot_nc) > 0.0 else 0.0
		var g_exp := ((float(r.tot_exp) / float(b.tot_exp)) - 1.0) * 100.0 if float(b.tot_exp) > 0.0 else 0.0
		# 纯元素池增幅增益（剥离附带主属性，严格对应「元素珠单独一条线」的边际值）
		var w_amp_num := 0.0
		var w_amp_den := 0.0
		for sid in b.by_skill:
			var bd := float(b.by_skill[sid])
			var bp := maxf(0.01, float(b.elem_pool.get(sid, 1.0)))
			var ap := maxf(0.01, float(r.elem_pool.get(sid, 1.0)))
			w_amp_num += bd * (ap / bp - 1.0)
			w_amp_den += bd
		var g_amp := (w_amp_num / w_amp_den) * 100.0 if w_amp_den > 0.0 else 0.0
		nc_gains.append(snappedf(g_nc, 0.01))
		exp_gains.append(snappedf(g_exp, 0.01))
		amp_gains.append(snappedf(g_amp, 0.01))
	XActor.read_end()
	XTianqiLedger.CAP_NINE = saved_cap
	_set_resonance_enabled(false)
	var out := {
		"inlaid": info.inlaid,
		"nc_seeds": nc_gains,
		"nc_med": snappedf(_median(nc_gains), 0.01),
		"exp_seeds": exp_gains,
		"exp_med": snappedf(_median(exp_gains), 0.01),
		"amp_seeds": amp_gains,
		"amp_med": snappedf(_median(amp_gains), 0.01),
		"cri_after": snappedf(cri_after * 100.0, 0.1),
	}
	if with_res and res_set_name != "":
		out["res_set"] = "%s(+%d%%)" % [res_set_name, int(res_set_pct)]
	return out


## 穷举可达武器孔宝珠族组合（每件武器孔装备同类最多 1 颗、最多 3 孔 -> 合法最多 3 族各 ×3；防具 4 族互不冲突已满镶）
## 候选集严格完备：角色伤害循环里出现过的全部元素族 ∪ {14 鹰眼(ATK/CRI), 15 灵慧(MAT)}（多系角色另补 8 幽影(ATK+MAT)）。
## 其余未出现元素族的属性行均被 14/15/防具 4 族严格支配（同属性跨族封顶 ATTR_CAP 3 颗），故数学上无遗漏。
func _pick_best_line_plans(skills: Array, env: Dictionary, elem_dmg: Dictionary, rank: int, aid: int, seg_key: String, base_s1: Dictionary, prebuilt_armors: Dictionary) -> Dictionary:
	var elem_cands := []
	for eid in elem_dmg:
		var fam := int(ELEM_TO_FAM.get(int(eid), -1))
		if fam >= 0 and WEAPON_FAMS.has(fam) and not elem_cands.has(fam):
			elem_cands.append(fam)
	var w_cands := elem_cands.duplicate()
	for extra in [14, 15]:  # 鹰眼(ATK/HIT/CRI)、灵慧(MAT/MDF/MEV)
		if not w_cands.has(extra):
			w_cands.append(extra)
	if elem_cands.size() >= 2 and not w_cands.has(8):
		w_cands.append(8)  # 幽影(暗+ATK+MAT)：多系物魔混伤时可能 1 族同时补双攻
	# 枚举全部大小 1..min(3, w_cands.size()) 的非空武器族子集（不能只试满 3 族：例如 169 路痴刀客 LUK/ATK 阈值下不镶鹰眼反而更高）
	var max_wf := mini(3, w_cands.size())
	var subsets := []
	for i in w_cands.size():
		subsets.append([w_cands[i]])
	if max_wf >= 2:
		for i in w_cands.size():
			for j in range(i + 1, w_cands.size()):
				subsets.append([w_cands[i], w_cands[j]])
	if max_wf >= 3:
		for i in w_cands.size():
			for j in range(i + 1, w_cands.size()):
				for k in range(j + 1, w_cands.size()):
					subsets.append([w_cands[i], w_cands[j], w_cands[k]])
	var best_nc_plan := []
	var best_nc_gain := -999.0
	var best_exp_plan := []
	var best_exp_gain := -999.0
	var cr_map: Dictionary = base_s1.get("crit_ratios", {})
	XTianqiLedger.CAP_NINE = false
	_set_resonance_enabled(false)
	for sub in subsets:
		var plan := []
		for f in sub:
			plan.append({"fam": int(f), "count": 3})
		for af in ARMOR_FAMS:
			plan.append({"fam": int(af), "count": 3})
		_apply_orbs(env.a, env.s, env.base_equips, env.weapon_slots, env.armor_slots, plan, rank, prebuilt_armors)
		var r := _eval_cycle(skills, env.a, env.e, env.logic, int(seeds[0]), aid, seg_key, cr_map)
		var g_nc := ((float(r.tot_nc) / float(base_s1.tot_nc)) - 1.0) * 100.0 if float(base_s1.tot_nc) > 0.0 else 0.0
		var g_exp := ((float(r.tot_exp) / float(base_s1.tot_exp)) - 1.0) * 100.0 if float(base_s1.tot_exp) > 0.0 else 0.0
		if g_nc > best_nc_gain + 1e-6:
			best_nc_gain = g_nc
			best_nc_plan = plan
		if g_exp > best_exp_gain + 1e-6:
			best_exp_gain = g_exp
			best_exp_plan = plan
	return {"nc_plan": best_nc_plan, "exp_plan": best_exp_plan, "tried": subsets.size()}


## 穷举角色所有出现过的元素系，找纯元素增幅最高与单族元素珠总增益最高的对口元素族
func _pick_best_elem_fam(skills: Array, env: Dictionary, elem_dmg: Dictionary, rank: int, aid: int, seg_key: String, base_s1: Dictionary) -> int:
	var cands := []
	for eid in elem_dmg:
		var fam := int(ELEM_TO_FAM.get(int(eid), -1))
		if fam >= 0 and not cands.has(fam):
			cands.append(fam)
	if cands.is_empty():
		return -1
	if cands.size() == 1:
		return int(cands[0])
	var best_fam := int(cands[0])
	var best_amp := -999.0
	var best_nc := -999.0
	var cr_map: Dictionary = base_s1.get("crit_ratios", {})
	XTianqiLedger.CAP_NINE = false
	_set_resonance_enabled(false)
	for fam in cands:
		_apply_orbs(env.a, env.s, env.base_equips, env.weapon_slots, env.armor_slots, [{"fam": int(fam), "count": 3}], rank)
		var r := _eval_cycle(skills, env.a, env.e, env.logic, int(seeds[0]), aid, seg_key, cr_map)
		var w_num := 0.0
		var w_den := 0.0
		for sid in base_s1.by_skill:
			var bd := float(base_s1.by_skill[sid])
			var bp := maxf(0.01, float(base_s1.elem_pool.get(sid, 1.0)))
			var ap := maxf(0.01, float(r.elem_pool.get(sid, 1.0)))
			w_num += bd * (ap / bp - 1.0)
			w_den += bd
		var g_amp := (w_num / w_den) * 100.0 if w_den > 0.0 else 0.0
		var g_nc := ((float(r.tot_nc) / float(base_s1.tot_nc)) - 1.0) * 100.0 if float(base_s1.tot_nc) > 0.0 else 0.0
		if g_amp > best_amp + 1e-6 or (absf(g_amp - best_amp) <= 1e-6 and g_nc > best_nc + 1e-6):
			best_amp = g_amp
			best_nc = g_nc
			best_fam = int(fam)
	return best_fam


func _pick_best_attr_fam(skills: Array, env: Dictionary, rank: int, aid: int, seg_key: String, base_s1: Dictionary) -> Dictionary:
	var best_nc_fam := 14
	var best_nc_gain := -999.0
	var best_exp_fam := 14
	var best_exp_gain := -999.0
	var cr_map: Dictionary = base_s1.get("crit_ratios", {})
	for fam in ATTR_FAMS:
		_apply_orbs(env.a, env.s, env.base_equips, env.weapon_slots, env.armor_slots, [{"fam": fam, "count": 3}], rank)
		var r := _eval_cycle(skills, env.a, env.e, env.logic, int(seeds[0]), aid, seg_key, cr_map)
		var g_nc := ((float(r.tot_nc) / float(base_s1.tot_nc)) - 1.0) * 100.0 if float(base_s1.tot_nc) > 0.0 else 0.0
		var g_exp := ((float(r.tot_exp) / float(base_s1.tot_exp)) - 1.0) * 100.0 if float(base_s1.tot_exp) > 0.0 else 0.0
		if g_nc > best_nc_gain + 1e-6:
			best_nc_gain = g_nc
			best_nc_fam = fam
		if g_exp > best_exp_gain + 1e-6:
			best_exp_gain = g_exp
			best_exp_fam = fam
	return {"nc_fam": best_nc_fam, "exp_fam": best_exp_fam}


func _measure_tank_def(env: Dictionary, rank: int, cap_nine: bool) -> Dictionary:
	var saved_cap := XTianqiLedger.CAP_NINE
	XTianqiLedger.CAP_NINE = cap_nine
	_set_resonance_enabled(false)
	_apply_orbs(env.a, env.s, env.base_equips, env.weapon_slots, env.armor_slots, [], rank)
	var a: XActor = env.a
	var mhp0 := float(a.mhp)
	var def0 := float(a.def)
	var mdf0 := float(a.mdf)
	var hrg0 := float(a.hrg)
	# 按敌攻等于角色物防、魔防均值折算受击通过率（50% 基准通过率，衡量有效生命 EHP = MHP / (0.5*p_pass + 0.5*m_pass)）
	var ref_atk := maxf(100.0, (def0 + mdf0) * 0.5)
	var ehp0 := mhp0 / (0.5 * XDamage.defense_rate(ref_atk, def0) + 0.5 * XDamage.defense_rate(ref_atk, mdf0))
	_apply_orbs(a, env.s, env.base_equips, env.weapon_slots, env.armor_slots, [{"fam": 10, "count": 3}, {"fam": 11, "count": 3}], rank)
	var mhp1 := float(a.mhp)
	var def1 := float(a.def)
	var mdf1 := float(a.mdf)
	var hrg1 := float(a.hrg)
	var ehp1 := mhp1 / (0.5 * XDamage.defense_rate(ref_atk, def1) + 0.5 * XDamage.defense_rate(ref_atk, mdf1))
	XTianqiLedger.CAP_NINE = saved_cap
	return {
		"ehp_gain_pct": snappedf((ehp1 / maxf(1.0, ehp0) - 1.0) * 100.0, 0.01),
		"mhp_gain_pct": snappedf((mhp1 / maxf(1.0, mhp0) - 1.0) * 100.0, 0.01),
		"def_gain_pct": snappedf((def1 / maxf(1.0, def0) - 1.0) * 100.0, 0.01),
		"hrg_delta_pct": snappedf((hrg1 - hrg0) * 100.0, 0.01),
	}


func _measure_heal_gain(heal_skills: Array, env: Dictionary, rank: int, aid: int, seg_key: String, cap_nine: bool) -> Dictionary:
	if heal_skills.is_empty():
		return {}
	var saved_cap := XTianqiLedger.CAP_NINE
	XTianqiLedger.CAP_NINE = cap_nine
	_set_resonance_enabled(false)
	_apply_orbs(env.a, env.s, env.base_equips, env.weapon_slots, env.armor_slots, [], rank)
	var b_vals := []
	for sd in seeds:
		b_vals.append(_eval_heal_cycle(heal_skills, env.a, env.logic, int(sd), aid, seg_key))
	_apply_orbs(env.a, env.s, env.base_equips, env.weapon_slots, env.armor_slots, [{"fam": 9, "count": 3}], rank)
	var gains := []
	for si in seeds.size():
		var v := _eval_heal_cycle(heal_skills, env.a, env.logic, int(seeds[si]), aid, seg_key)
		var g := ((v / float(b_vals[si])) - 1.0) * 100.0 if float(b_vals[si]) > 0.0 else 0.0
		gains.append(snappedf(g, 0.01))
	XTianqiLedger.CAP_NINE = saved_cap
	return {"heal_skills": heal_skills.size(), "heal_seeds": gains, "heal_med": snappedf(_median(gains), 0.01)}


func _measure_one(aid: int, form_key := "") -> Dictionary:
	var role := _actor_role(aid)
	var tier_cls := _actor_tier(aid)
	var aname := str(XDB.rec("Actors", aid).get("name", "#%d" % aid))
	var seg_rows := {}
	var art_fb_any := false
	var w_slots_grad := 3

	for seg in SEGMENTS:
		var skey := str(seg.key)
		if not segments_filter.is_empty() and not segments_filter.has(skey):
			continue
		var orb_rank := int(seg.orb_rank)
		var env := _build_env(aid, seg, "opt")
		if bool(env.art_fallback):
			art_fb_any = true
		if skey == "grad":
			w_slots_grad = int(env.weapon_slot_count)

		var a: XActor = env.a
		var collected := _collect_cycle_skills(aid, a, form_key)
		var raw_dmg: Array = collected.dmg
		var heal_skills: Array = collected.heal
		if raw_dmg.is_empty():
			raw_dmg = [XDB.rec("Skills", 1)]

		XTianqiLedger.CAP_NINE = false
		_set_resonance_enabled(false)
		var pre := _eval_cycle(raw_dmg, a, env.e, env.logic, int(seeds[0]), aid, skey)
		var dmg_dedup := _dedup_by_variant(raw_dmg, pre.by_skill)
		if dmg_dedup.is_empty():
			dmg_dedup = [XDB.rec("Skills", 1)]

		# 统计主系、副系占比
		var elem_dmg := {}
		var pre_tot := 0.0
		for sk in dmg_dedup:
			var sid := int(sk.id)
			var dv := float(pre.by_skill.get(sid, 0.0))
			var eid := int(pre.elem_of_sk.get(sid, 1))
			pre_tot += dv
			elem_dmg[eid] = float(elem_dmg.get(eid, 0.0)) + dv
		var elem_sorted := []
		for eid in elem_dmg:
			elem_sorted.append({"eid": int(eid), "dmg": float(elem_dmg[eid])})
		elem_sorted.sort_custom(func(x, y): return float(x.dmg) > float(y.dmg))
		var dom_eid := int(elem_sorted[0].eid) if not elem_sorted.is_empty() else 1
		var dom_share := (float(elem_sorted[0].dmg) / pre_tot) if (not elem_sorted.is_empty() and pre_tot > 0.0) else 0.0
		var sec_eid := int(elem_sorted[1].eid) if elem_sorted.size() >= 2 else 0
		var sec_share := (float(elem_sorted[1].dmg) / pre_tot) if (elem_sorted.size() >= 2 and pre_tot > 0.0) else 0.0

		# opt 试验分支（CAP_NINE=false）无宝珠 3 种子基线
		var base_opt := []
		XActor.read_begin()
		for sd in seeds:
			base_opt.append(_eval_cycle(dmg_dedup, a, env.e, env.logic, int(sd), aid, skey))
		XActor.read_end()
		var base_cri := snappedf(float(base_opt[0].cri) * 100.0, 0.1)

		# 1) 本系元素珠 × 3（0 共鸣，穷举该角色所有出现过的元素系取最优）
		var dom_fam := _pick_best_elem_fam(dmg_dedup, env, elem_dmg, orb_rank, aid, skey, base_opt[0])
		var elem_plan := [] if dom_fam < 0 else [{"fam": dom_fam, "count": 3}]
		var res_elem := _measure_plan_vs_base(base_opt, dmg_dedup, env, elem_plan, orb_rank, aid, skey, false, false)

		# 2) 纯属性／暴击珠 × 3（0 共鸣，穷举 6 个纯属性族取最优）
		var best_attr := _pick_best_attr_fam(dmg_dedup, env, orb_rank, aid, skey, base_opt[0])
		var res_attr_nc := _measure_plan_vs_base(base_opt, dmg_dedup, env, [{"fam": int(best_attr.nc_fam), "count": 3}], orb_rank, aid, skey, false, false)
		var res_attr_exp := res_attr_nc if int(best_attr.exp_fam) == int(best_attr.nc_fam) else _measure_plan_vs_base(base_opt, dmg_dedup, env, [{"fam": int(best_attr.exp_fam), "count": 3}], orb_rank, aid, skey, false, false)

		# 3) 宝珠单线最优合法满镶（纯 2G 无 2H 共鸣，穷举可达武器族子集 × 全防具 4 族，分别求不计暴击最优与含暴击期望最优）
		var prebuilt_armors := _prebuild_full_armors(env.s, env.base_equips, env.armor_slots, orb_rank)
		var best_lines := _pick_best_line_plans(dmg_dedup, env, elem_dmg, orb_rank, aid, skey, base_opt[0], prebuilt_armors)
		var line_nc_plan: Array = best_lines.nc_plan
		var line_exp_plan: Array = best_lines.exp_plan
		var res_line_nc := _measure_plan_vs_base(base_opt, dmg_dedup, env, line_nc_plan, orb_rank, aid, skey, false, false, prebuilt_armors)
		var res_line_exp := res_line_nc if line_exp_plan == line_nc_plan else _measure_plan_vs_base(base_opt, dmg_dedup, env, line_exp_plan, orb_rank, aid, skey, false, false, prebuilt_armors)
		var res_line := {
			"tried_subsets": int(best_lines.tried),
			"inlaid_nc": res_line_nc.inlaid,
			"inlaid_exp": res_line_exp.inlaid,
			"nc_seeds": res_line_nc.nc_seeds,
			"nc_med": res_line_nc.nc_med,
			"exp_seeds": res_line_exp.exp_seeds,
			"exp_med": res_line_exp.exp_med,
			"amp_med": res_line_nc.amp_med,
			"cri_after": res_line_exp.cri_after,
		}

		# 4) 旧规则对照（CAP_NINE=true）、现网 2H 共鸣实测与基准配（养成 80%）（毕业档全跑，段五附旧对照）
		var ctrl_old := {}
		var res_with_2h := {}
		var bench_data := {}
		if skey == "seg5" or skey == "grad":
			XTianqiLedger.CAP_NINE = true
			_set_resonance_enabled(false)
			_apply_orbs(a, env.s, env.base_equips, env.weapon_slots, env.armor_slots, [], orb_rank)
			var base_old := []
			XActor.read_begin()
			for sd in seeds:
				base_old.append(_eval_cycle(dmg_dedup, a, env.e, env.logic, int(sd), aid, skey))
			XActor.read_end()
			var old_elem := _measure_plan_vs_base(base_old, dmg_dedup, env, elem_plan, orb_rank, aid, skey, true, false)
			var old_attr := _measure_plan_vs_base(base_old, dmg_dedup, env, [{"fam": int(best_attr.nc_fam), "count": 3}], orb_rank, aid, skey, true, false)
			var old_line_nc := _measure_plan_vs_base(base_old, dmg_dedup, env, line_nc_plan, orb_rank, aid, skey, true, false, prebuilt_armors)
			var old_line_exp := old_line_nc if line_exp_plan == line_nc_plan else _measure_plan_vs_base(base_old, dmg_dedup, env, line_exp_plan, orb_rank, aid, skey, true, false, prebuilt_armors)
			ctrl_old = {
				"elem_nc_med": old_elem.nc_med,
				"elem_amp_med": old_elem.amp_med,
				"attr_nc_med": old_attr.nc_med,
				"line_nc_med": old_line_nc.nc_med,
				"line_exp_med": old_line_exp.exp_med,
			}
		if skey == "grad":
			res_with_2h = _measure_plan_vs_base(base_opt, dmg_dedup, env, line_exp_plan, orb_rank, aid, skey, false, true, prebuilt_armors)
			# 基准配（养成 80%，验 35% 上限）
			var env_b := _build_env(aid, seg, "bench")
			var prebuilt_armors_b := _prebuild_full_armors(env_b.s, env_b.base_equips, env_b.armor_slots, orb_rank)
			XTianqiLedger.CAP_NINE = false
			_set_resonance_enabled(false)
			var base_b := []
			XActor.read_begin()
			for sd in seeds:
				base_b.append(_eval_cycle(dmg_dedup, env_b.a, env_b.e, env_b.logic, int(sd), aid, skey))
			XActor.read_end()
			var b_elem := _measure_plan_vs_base(base_b, dmg_dedup, env_b, elem_plan, orb_rank, aid, skey, false, false)
			var b_attr := _measure_plan_vs_base(base_b, dmg_dedup, env_b, [{"fam": int(best_attr.nc_fam), "count": 3}], orb_rank, aid, skey, false, false)
			var b_line_nc := _measure_plan_vs_base(base_b, dmg_dedup, env_b, line_nc_plan, orb_rank, aid, skey, false, false, prebuilt_armors_b)
			var b_line_exp := b_line_nc if line_exp_plan == line_nc_plan else _measure_plan_vs_base(base_b, dmg_dedup, env_b, line_exp_plan, orb_rank, aid, skey, false, false, prebuilt_armors_b)
			bench_data = {
				"elem_nc_med": b_elem.nc_med,
				"elem_amp_med": b_elem.amp_med,
				"attr_nc_med": b_attr.nc_med,
				"line_nc_med": b_line_nc.nc_med,
				"line_nc_seeds": b_line_nc.nc_seeds,
				"line_exp_med": b_line_exp.exp_med,
				"line_exp_seeds": b_line_exp.exp_seeds,
			}

		# 5) 坦克守珠与治疗春泽珠补充（grad）
		var tank_def := {}
		var tank_def_old := {}
		var heal_res := {}
		if skey == "grad":
			if role == "坦克" or float(res_line.nc_med) < 8.0:
				tank_def = _measure_tank_def(env, orb_rank, false)
				tank_def_old = _measure_tank_def(env, orb_rank, true)
			if not heal_skills.is_empty():
				heal_res = _measure_heal_gain(heal_skills, env, orb_rank, aid, skey, false)

		var grad_open := bool(seg.grad_open)
		var line_nc := float(res_line.nc_med)
		var line_exp := float(res_line.exp_med)
		var elem_amp := float(res_elem.amp_med)
		var attr_nc := float(res_attr_nc.nc_med)
		var st_line_nc := "过线" if line_nc >= 8.0 else ("过渡段" if not grad_open else "已开放但没有合格配法")
		var st_line_exp := "过线" if line_exp >= 8.0 else ("过渡段" if not grad_open else "已开放但没有合格配法")
		var st_elem_amp := "过线" if elem_amp >= 8.0 else ("过渡段" if not grad_open else "已开放但没有合格配法")
		var st_attr_nc := "过线" if attr_nc >= 8.0 else ("过渡段" if not grad_open else "已开放但没有合格配法")

		seg_rows[skey] = {
			"grad_open": grad_open,
			"orb_rank": orb_rank,
			"moves": dmg_dedup.size(),
			"dom_eid": dom_eid,
			"dom_share": snappedf(dom_share * 100.0, 0.1),
			"sec_eid": sec_eid,
			"sec_share": snappedf(sec_share * 100.0, 0.1),
			"base_cri": base_cri,
			"status_line_nc": st_line_nc,
			"status_line_exp": st_line_exp,
			"status_elem_amp": st_elem_amp,
			"status_attr_nc": st_attr_nc,
			"elem3": res_elem,
			"attr3_nc": res_attr_nc,
			"attr3_exp": res_attr_exp,
			"line_2g": res_line,
			"ctrl_old": ctrl_old,
			"with_2h": res_with_2h,
			"bench": bench_data,
			"tank_def": tank_def,
			"tank_def_old": tank_def_old,
			"heal": heal_res,
		}

	return {
		"actor_id": aid,
		"form": form_key,
		"name": aname + ("" if form_key == "" else ("[" + form_key + "]")),
		"role": role,
		"tier": tier_cls,
		"weapon_slots_grad": w_slots_grad,
		"art_fallback": art_fb_any,
		"segments": seg_rows,
	}


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	XMessageBox.auto = true
	var saved_deck := XTianqiElements.DECK
	var saved_cap := XTianqiLedger.CAP_NINE
	var saved_links := XTianqiBrandRealm.LINKS_ENABLED
	XTianqiElements.DECK = false
	XTianqiBrandRealm.LINKS_ENABLED = false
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
		if done % 15 == 0 or done == ids.size():
			print("T550_PROGRESS|%d/%d|elapsed=%.2fs" % [done, ids.size(), float(Time.get_ticks_msec() - t0) / 1000.0])

	var summary := {}
	var active_segs := []
	for seg in SEGMENTS:
		var sk := str(seg.key)
		if segments_filter.is_empty() or segments_filter.has(sk):
			active_segs.append(sk)
	for skey in active_segs:
		var pass_line_nc := 0
		var pass_line_exp := 0
		var pass_elem_amp := 0
		var pass_attr_nc := 0
		var over35_opt_nc := 0
		var over35_opt_exp := 0
		var over35_bench_nc := 0
		var over35_bench_exp := 0
		var fail_line_nc := []
		var fail_line_exp := []
		var fail_elem_amp := []
		var fail_attr_nc := []
		for r in rows:
			if int(r.actor_id) == 176 and str(r.form) != "arm":
				continue
			var sr: Dictionary = r.segments[skey]
			if str(sr.status_line_nc) == "过线":
				pass_line_nc += 1
			elif str(sr.status_line_nc) == "已开放但没有合格配法":
				fail_line_nc.append({"id": r.actor_id, "name": r.name, "role": r.role, "med": sr.line_2g.nc_med, "dom_eid": sr.dom_eid, "dom_share": sr.dom_share})
			if str(sr.status_line_exp) == "过线":
				pass_line_exp += 1
			elif str(sr.status_line_exp) == "已开放但没有合格配法":
				fail_line_exp.append({"id": r.actor_id, "name": r.name, "role": r.role, "med": sr.line_2g.exp_med, "dom_eid": sr.dom_eid, "dom_share": sr.dom_share})
			if str(sr.status_elem_amp) == "过线":
				pass_elem_amp += 1
			elif str(sr.status_elem_amp) == "已开放但没有合格配法":
				fail_elem_amp.append({"id": r.actor_id, "name": r.name, "role": r.role, "med": sr.elem3.amp_med, "dom_eid": sr.dom_eid, "dom_share": sr.dom_share})
			if str(sr.status_attr_nc) == "过线":
				pass_attr_nc += 1
			elif str(sr.status_attr_nc) == "已开放但没有合格配法":
				fail_attr_nc.append({"id": r.actor_id, "name": r.name, "role": r.role, "med": sr.attr3_nc.nc_med, "dom_eid": sr.dom_eid})
			if float(sr.line_2g.nc_med) > 35.0:
				over35_opt_nc += 1
			if float(sr.line_2g.exp_med) > 35.0:
				over35_opt_exp += 1
			if sr.bench is Dictionary and not (sr.bench as Dictionary).is_empty():
				if float(sr.bench.line_nc_med) > 35.0:
					over35_bench_nc += 1
				if float(sr.bench.line_exp_med) > 35.0:
					over35_bench_exp += 1
		summary[skey] = {
			"pass_line_nc": pass_line_nc, "fail_line_nc_cnt": fail_line_nc.size(),
			"pass_line_exp": pass_line_exp, "fail_line_exp_cnt": fail_line_exp.size(),
			"pass_elem_amp": pass_elem_amp, "fail_elem_amp_cnt": fail_elem_amp.size(),
			"pass_attr_nc": pass_attr_nc, "fail_attr_nc_cnt": fail_attr_nc.size(),
			"over35_opt_nc": over35_opt_nc, "over35_opt_exp": over35_opt_exp,
			"over35_bench_nc": over35_bench_nc, "over35_bench_exp": over35_bench_exp,
			"fail_line_nc": fail_line_nc, "fail_line_exp": fail_line_exp,
			"fail_elem_amp": fail_elem_amp, "fail_attr_nc": fail_attr_nc,
		}

	var elapsed_s := snappedf(float(Time.get_ticks_msec() - t0) / 1000.0, 0.01)
	var out := {
		"actors_arg": actors_arg,
		"seeds": seeds,
		"elapsed_sec": elapsed_s,
		"count": rows.size(),
		"summary": summary,
		"rows": rows,
	}
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(out, " "))
	var gsum: Dictionary = summary.get("grad", {})
	print("T550_SUMMARY=" + JSON.stringify({
		"elapsed_sec": elapsed_s,
		"count": rows.size(),
		"grad_pass_line_nc": gsum.get("pass_line_nc", 0),
		"grad_fail_line_nc": gsum.get("fail_line_nc_cnt", 0),
		"grad_pass_line_exp": gsum.get("pass_line_exp", 0),
		"grad_fail_line_exp": gsum.get("fail_line_exp_cnt", 0),
		"grad_pass_elem_amp": gsum.get("pass_elem_amp", 0),
		"grad_fail_elem_amp": gsum.get("fail_elem_amp_cnt", 0),
		"grad_pass_attr_nc": gsum.get("pass_attr_nc", 0),
		"grad_fail_attr_nc": gsum.get("fail_attr_nc_cnt", 0),
		"grad_over35_opt_nc": gsum.get("over35_opt_nc", 0),
		"grad_over35_opt_exp": gsum.get("over35_opt_exp", 0),
		"grad_over35_bench_nc": gsum.get("over35_bench_nc", 0),
		"grad_over35_bench_exp": gsum.get("over35_bench_exp", 0),
	}))
	XTianqiElements.DECK = saved_deck
	XTianqiLedger.CAP_NINE = saved_cap
	XTianqiBrandRealm.LINKS_ENABLED = saved_links
	XTianqiOrbs.clear_cache()
	XState.current = null
	get_tree().quit.call_deferred(0)
