extends RefCounted
## 【小A·T984】重量前新字段与机制严格检查（T977 攻击速度、T978 回响/红印/冥羽/吸血、T718 狂妄穿透）。
## 规则：
## - 正式重量（默认严格模式）：任何缺失项都必须明确报错并返回 ok=false，绝不悄悄按 0 算。
## - 基线验通模式（--allow-pre-merge）：允许在 main 186e87af0 上验通流程，但缺失字段一律填 null 并在 pre_merge_missing 显式登记。


static func _has_static(script_res: GDScript, method_name: String) -> bool:
	if script_res == null:
		return false
	for m in script_res.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false


static func _has_const(script_res: GDScript, const_name: String) -> bool:
	if script_res == null:
		return false
	return script_res.get_script_constant_map().has(const_name)


static func _find_echo_affix_keys() -> Dictionary:
	var raw_text := FileAccess.get_file_as_string("res://modes/xiyou/tianqi_data/affix_table.json")
	var parsed = JSON.parse_string(raw_text)
	var out := {"phys_key": "", "magic_key": "", "legacy_recast": false}
	if not (parsed is Dictionary):
		return out
	var pool: Array = []
	for k in parsed:
		var v = parsed[k]
		if v is Array:
			for row in v:
				if row is Dictionary:
					pool.append(row)
		elif v is Dictionary:
			for subk in v:
				var subv = v[subk]
				if subv is Dictionary:
					var copy: Dictionary = (subv as Dictionary).duplicate()
					if not copy.has("key"):
						copy["key"] = str(subk)
					pool.append(copy)
				elif subv is Array:
					for row in subv:
						if row is Dictionary:
							pool.append(row)
	for row in pool:
		var key := str(row.get("key", ""))
		var nm := str(row.get("name", ""))
		if key == "recast":
			out.legacy_recast = true
		var kl := key.to_lower()
		if nm.contains("战技回响") or kl in ["phys_echo", "skill_echo", "martial_echo", "echo_phys", "echo_skill", "recast_phys", "recast_skill"]:
			out.phys_key = key
		if nm.contains("魔法回响") or kl in ["magic_echo", "spell_echo", "echo_magic", "echo_spell", "recast_magic"]:
			out.magic_key = key
	return out


## 执行全部前置探针（需在启封存档状态下调用以实测 T718）
static func inspect(state: XState = null) -> Dictionary:
	var missing := []
	var details := {}
	# 1. T977 攻击速度新接口（见 luiluu/t977: core/tianqi_attack_line.gd）
	var atk_script: GDScript = load("res://modes/xiyou/core/tianqi_attack_line.gd")
	var has_speed := _has_static(atk_script, "speed") and _has_const(atk_script, "UNIT") and _has_static(atk_script, "is_tail") and _has_static(atk_script, "outer_pct")
	details["t977_speed"] = has_speed
	if not has_speed:
		missing.append("t977_attack_speed_missing")

	# 2. T978 战技/魔法回响拆分词条 + 吸血新算法 + 红印不补 + 冥羽固定段
	var echo_info := _find_echo_affix_keys()
	var has_echo_split := str(echo_info.phys_key) != "" and str(echo_info.magic_key) != "" and not bool(echo_info.legacy_recast)
	details["t978_echo_affix"] = echo_info
	if not has_echo_split:
		missing.append("t978_echo_split_missing")

	var af_script: GDScript = load("res://modes/xiyou/core/tianqi_affix_battle.gd")
	var af_src := af_script.source_code if af_script != null else ""
	var has_t978_ls := af_src.contains("0.25") and not af_src.contains("WEAPON_STEAL_CAP") or _has_const(af_script, "LIFESTEAL_EFF") or _has_const(af_script, "LS_SUB_RATE") or _has_const(af_script, "LS_AOE_RATE") or af_src.contains("吸血效率") or af_src.contains("回响")
	# 进一步检查：旧 20% 施放上限常表现为 recast_ls / 0.20；若仍存在 legacy_recast 且无新效率常量，明确判缺
	if not has_echo_split and not (_has_const(af_script, "LIFESTEAL_EFF") or _has_const(af_script, "LS_SUB_RATE")):
		has_t978_ls = false
	details["t978_lifesteal"] = has_t978_ls
	if not has_t978_ls:
		missing.append("t978_lifesteal_missing")

	# 3. T718 狂妄穿透对物理普攻 SK 1（hitType=2）生效
	var has_t718 := false
	var hub_script: GDScript = load("res://modes/xiyou/core/hubris.gd")
	if state != null and XTianqiResist.kinds_on():
		var probe_a: XActor = state.actor(1)
		if probe_a != null:
			var saved_eq := probe_a.equips.duplicate()
			var slot := probe_a.equip_slots().find(int(XDB.rec("Armors", 7902).get("etypeId", 13)))
			if slot >= 0:
				probe_a.equips[slot] = XGear.template("armor", 7902)
				probe_a.refresh_passive()
				var ops := XHubris.damage_ops(XDB.rec("Skills", 1), probe_a)
				has_t718 = not ops.is_empty()
				probe_a.equips = saved_eq
				probe_a.refresh_passive()
	elif hub_script != null:
		has_t718 = hub_script.source_code.contains("XTianqiResist.type_of")
	details["t718_hubris"] = has_t718
	if not has_t718:
		missing.append("t718_hubris_phys_missing")

	return {"ok": missing.is_empty(), "missing": missing, "details": details}


## 读取角色主动普攻的攻击速度（百分比，如 240.0）；读不到返回 null，绝不按 0 算
static func read_attack_speed_pct(a: XActor, sk: Dictionary):
	var atk_script: GDScript = load("res://modes/xiyou/core/tianqi_attack_line.gd")
	if not _has_static(atk_script, "speed") or not _has_const(atk_script, "UNIT"):
		return null
	var unit := float(atk_script.get_script_constant_map().get("UNIT", 10000))
	var sp = atk_script.call("speed", a, sk)
	return snappedf(float(sp) * 100.0 / unit, 0.01)


## 读取角色的战技回响 / 魔法回响百分比；T978 未合时返回 {phys: null, magic: null}，绝不按 0 算
static func read_echo_pct(a: XActor, echo_info: Dictionary) -> Dictionary:
	var pk := str(echo_info.get("phys_key", ""))
	var mk := str(echo_info.get("magic_key", ""))
	if pk == "" or mk == "" or bool(echo_info.get("legacy_recast", true)):
		return {"phys": null, "magic": null}
	var af_script: GDScript = load("res://modes/xiyou/core/tianqi_affix_battle.gd")
	var phys_v = null
	var magic_v = null
	if _has_static(af_script, "echo_rate"):
		phys_v = float(af_script.call("echo_rate", a, "physical"))
		magic_v = float(af_script.call("echo_rate", a, "magical"))
	elif _has_static(af_script, "_pv"):
		phys_v = float(af_script.call("_pv", a, pk))
		magic_v = float(af_script.call("_pv", a, mk))
	return {"phys": phys_v, "magic": magic_v}


## 统一入口校验：不满足且没传 --allow-pre-merge 时直接打印明确错误返回 false
static func enforce(state: XState, allow_pre_merge: bool, tag: String) -> Dictionary:
	var info := inspect(state)
	info["allow_pre_merge"] = allow_pre_merge
	if not bool(info.ok):
		for m in info.missing:
			print("T984_PREFLIGHT_MISSING|%s|%s" % [tag, m])
		if not allow_pre_merge:
			push_error("T984_PREFLIGHT_FAIL [%s]: 缺少前置新字段，禁止悄悄按 0 算：%s" % [tag, "; ".join(PackedStringArray(info.missing))])
	return info
