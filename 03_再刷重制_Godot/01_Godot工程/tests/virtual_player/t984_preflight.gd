extends RefCounted
## 【小A·T984】重量前新字段与机制严格检查（T977 攻击速度、T978 回响/吸血、T718 狂妄穿透）。
## 规则：
## - 正式重量（默认严格模式）：任何缺失项都必须明确报错并返回 ok=false，绝不悄悄按 0 算。
## - 基线验通模式（--allow-pre-merge）：允许在前置卡未合齐时验通流程，但缺失字段一律填 null 并在 pre_merge_missing 显式登记。
## - T978 门禁按 XTianqiEcho.chance(a, "zhan"／"mo") 与 XTianqiAffixBattle.STEAL_EFF 检查（待 luiluu/t978 交单后试合定稿）。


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


static func _load_echo_script() -> GDScript:
	var path := "res://modes/xiyou/core/tianqi_echo.gd"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as GDScript


## 执行全部前置探针（需在启封存档状态下调用以实测 T718）
static func inspect(state: XState = null) -> Dictionary:
	var missing := []
	var details := {}
	# 1. T977 攻击速度新接口（core/tianqi_attack_line.gd）
	var atk_script: GDScript = load("res://modes/xiyou/core/tianqi_attack_line.gd")
	var has_speed := _has_static(atk_script, "speed") and _has_const(atk_script, "UNIT") and _has_static(atk_script, "is_tail") and _has_static(atk_script, "outer_pct")
	details["t977_speed"] = has_speed
	if not has_speed:
		missing.append("t977_attack_speed_missing")

	# 2. T978 回响（XTianqiEcho.chance(a, "zhan"/"mo")）＋吸血新算法（XTianqiAffixBattle.STEAL_EFF）
	var echo_script := _load_echo_script()
	var has_echo := _has_static(echo_script, "chance")
	details["t978_echo"] = has_echo
	if not has_echo:
		missing.append("t978_echo_split_missing")

	var af_script: GDScript = load("res://modes/xiyou/core/tianqi_affix_battle.gd")
	var has_t978_ls := _has_const(af_script, "STEAL_EFF")
	details["t978_lifesteal"] = has_t978_ls
	if not has_t978_ls:
		missing.append("t978_lifesteal_missing")

	# 3. T718 狂妄穿透对物理普攻 SK 1（hitType=2）生效
	var has_t718 := false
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


## 读取角色的战技回响 / 魔法回响百分比（直接调 XTianqiEcho.chance(a, "zhan"/"mo")）；未合 T978 返回 null，绝不按 0 算
static func read_echo_pct(a: XActor) -> Dictionary:
	var echo_script := _load_echo_script()
	if not _has_static(echo_script, "chance"):
		return {"phys": null, "magic": null}
	return {
		"phys": snappedf(float(echo_script.call("chance", a, "zhan")), 0.01),
		"magic": snappedf(float(echo_script.call("chance", a, "mo")), 0.01),
	}


## 读取某招对应的回响种类（"zhan" / "mo" / ""）
static func echo_kind_of(sk: Dictionary) -> String:
	var echo_script := _load_echo_script()
	if _has_static(echo_script, "kind_of"):
		return str(echo_script.call("kind_of", sk))
	if sk.is_empty():
		return ""
	var k := XTianqiResist.type_of(sk)
	return "zhan" if k == "physical" else ("mo" if k == "magical" else "")


## 统一入口校验：不满足且没传 --allow-pre-merge 时直接打印明确错误返回 ok=false
static func enforce(state: XState, allow_pre_merge: bool, tag: String) -> Dictionary:
	var info := inspect(state)
	info["allow_pre_merge"] = allow_pre_merge
	if not bool(info.ok):
		for m in info.missing:
			print("T984_PREFLIGHT_MISSING|%s|%s" % [tag, m])
		if not allow_pre_merge:
			push_error("T984_PREFLIGHT_FAIL [%s]: 缺少前置新字段，禁止悄悄按 0 算：%s" % [tag, "; ".join(PackedStringArray(info.missing))])
	return info
