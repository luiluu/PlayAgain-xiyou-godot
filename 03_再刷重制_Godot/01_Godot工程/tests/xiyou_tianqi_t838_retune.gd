extends Node
## T838（D468～D471，Kyo 12-17 事项 73／94）：启封复量调整专项。
## 一、收高 T838A：诛仙物攻倍率 ×3→×1.6、惠惠／希格雯／桑克莱／涅斐莉／窃格瓦拉主招系数、咩咩子破棘灭尽旋 ×0.7；
##     开关只改这几招，技能表里别的招一个不动。
## 二、生命算伤 T838B：钟离天星·陨、谷雨储备终结；钟离、谷雨的护盾、治疗、储备等其余招与参数不动。
## 三、原版装备元素上限 +30%（EQUIP_ELEM_CAP）。
## 四、止戈（补段 5→1、不吃红印攻次、每段增伤 1%）、斩风（多打的那下半伤）、钝锋（上限 15%）；红印别的武器不动。
## 五、五条悟职业能拿法杖，匕首、太刀照旧；142 不动。
## 六、每个开关关掉回原值；西游档零改动（技能、角色特性、读档说明重写都不碰西游档）。

var results: Array = []
const ZHUXIAN := 162
const GUYU := 175
const A_SKILLS := ["10008", "10006", "10007", "5625", "5421", "6913", "3517"]
const B_SKILLS := ["5670", "5673", "10292"]


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _tq_state(extra: Array = []) -> XState:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var lineup := [w[0], w[1], w[2]]
	var s := XTianqi.start_new_game(3, "lianyu", lineup)
	XTianqi.take_pending()
	XState.current = s
	for id in lineup + extra:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	return s


func _west_state() -> XState:
	var s := XState.new_game_blank()
	s.difficulty = 3
	s.add_actor(1)
	s.map_id = 4
	XState.current = s
	return s


## 技能表里全部技能的 spec 快照（JSON 串，比较用）
func _snapshot() -> Dictionary:
	var out := {}
	for k in XTianqiSkills.data().get("skills", {}).keys():
		out[str(k)] = JSON.stringify(XTianqiSkills.spec(int(k)))
	return out


func _diff(a: Dictionary, b: Dictionary) -> Array:
	var out := []
	for k in a:
		if str(a[k]) != str(b.get(k, "")):
			out.append(k)
	out.sort()
	return out


func _coef(id: int) -> float:
	return float(XTianqiSkills.spec(id).get("damage", {}).get("coef", 0))


func _stat(id: int, k: String) -> float:
	return float(XTianqiSkills.spec(id).get("damage", {}).get("stats", {}).get(k, 0))


func _trait_val(a: XActor, code: int, data_id: int) -> float:
	var obj := XTianqiSkills.actor_trait_obj(a, XDB.rec("Actors", int(a.actor_id)))
	for t in obj.get("traits", []):
		if int(t.code) == code and int(t.dataId) == data_id:
			return float(t.value)
	return -1.0


func _run() -> void:
	XMessageBox.auto = true
	seed(20261217)
	XGojo.unlock_override = 1
	_check("defaults_on", XTianqiBase.TUNE_T838A and XTianqiBase.TUNE_T838B and XTianqiLedger.EQUIP_ELEM_CAP and XTianqiGear.ARMOR_FINAL
		and XTianqiBreaker.ZHANFENG_HALF_HIT and XTianqiBreaker.DUNFENG_CRIT_CAP and XTianqiQiyinEffects.ZHIGE_T838 and XGojo.STAFF)
	_skills()
	_traits()
	_ledger()
	_zhige()
	_breaker()
	_gojo()
	_gojo_pages()
	_craft_preview()
	_warehouses()
	_west()
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		print("%s:%s -> %s" % ["PASS" if x.passed else "FAIL", x.name, str(x.detail)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


func _skills() -> void:
	_tq_state()
	XTianqiSkills.reload_table()
	var on := _snapshot()
	var on_vals := [_coef(10008), _stat(5625, "mhp") * _coef(5625), _coef(5421), _coef(6913), _coef(3517), _stat(5673, "mhp"), XGuyu.tq_pct("finish_pct", 100.0)]
	XTianqiBase.TUNE_T838A = false
	XTianqiSkills.reload_table()
	var off_a := _snapshot()
	var off_a_vals := [_coef(10008), _stat(5625, "mhp") * _coef(5625), _coef(5421), _coef(6913), _coef(3517)]
	XTianqiBase.TUNE_T838B = false
	XTianqiSkills.reload_table()
	var off_ab := _snapshot()
	var off_b_vals := [_stat(5673, "mhp"), XGuyu.tq_pct("finish_pct", 100.0)]
	XTianqiBase.TUNE_T838A = true
	XTianqiBase.TUNE_T838B = true
	XTianqiSkills.reload_table()
	_check("a.values_on", on_vals.slice(0, 5) == [2.0, 0.07, 0.7, 2.5, 2.4] and _coef(10006) == 3.0 and _coef(10007) == 2.5, on_vals)
	_check("a.values_off", off_a_vals == [4.0, 0.1, 0.9, 3.0, 3.0], off_a_vals)
	_check("a.only_five_skills", _diff(on, off_a) == _sorted(A_SKILLS), _diff(on, off_a))  # 五条悟等别的招系数不动
	_check("b.values_on", is_equal_approx(on_vals[5], 0.02) and is_equal_approx(on_vals[6], 0.03), on_vals)
	_check("b.values_off", is_equal_approx(off_b_vals[0], 0.07) and is_equal_approx(off_b_vals[1], 0.07), off_b_vals)
	# 钟离、谷雨：除了天星·陨和终结说明，别的招（护盾、治疗、储备）一个不动
	_check("b.only_damage_skills", _diff(off_a, off_ab) == _sorted(B_SKILLS), _diff(off_a, off_ab))
	_check("b.yanji_mhp_only", is_equal_approx(float(JSON.parse_string(on["5670"]).damage.stats.mhp), 0.005) and JSON.parse_string(on["5670"]).damage.stats.atk == JSON.parse_string(off_ab["5670"]).damage.stats.atk, [on["5670"].length(), off_ab["5670"].length()])
	var zl = JSON.parse_string(on["5673"])
	_check("b.zhongli_dmg_only", zl is Dictionary and str(zl.get("desc", "")).contains("生命上限4%") and str(zl.get("desc", "")).contains("生命上限2%"), zl.get("desc") if zl is Dictionary else zl)
	var gy_on: Dictionary = XTianqiSkills.data().get("actors", {}).get(str(GUYU), {})
	XTianqiBase.TUNE_T838B = false
	XTianqiSkills.reload_table()
	var gy_off: Dictionary = XTianqiSkills.data().get("actors", {}).get(str(GUYU), {})
	XTianqiBase.TUNE_T838B = true
	XTianqiSkills.reload_table()
	var keys_diff := []
	for k in gy_on.keys() + gy_off.keys():
		if str(gy_on.get(k)) != str(gy_off.get(k)) and not keys_diff.has(k):
			keys_diff.append(k)
	_check("b.guyu_only_finish_pct", keys_diff == ["finish_pct"], keys_diff)  # 治疗比例 heal_pct 等不动
	# 咩咩子破棘灭尽旋
	var mm_on := XTianqiMiemiezi.dive_mult()
	XTianqiBase.TUNE_T838A = false
	var mm_off := XTianqiMiemiezi.dive_mult()
	XTianqiBase.TUNE_T838A = true
	_check("a.miemiezi_dive", is_equal_approx(mm_on, 0.7) and mm_off == 1.0, [mm_on, mm_off])
	# 卡面跟真实值
	_check("a.cards_follow", str(XTianqiSkills.spec(10008).desc).contains("魔法攻击×2") and str(XTianqiSkills.spec(5625).desc).contains("生命上限×7%")
		and str(XTianqiSkills.spec(5421).desc).contains("物理攻击×70%") and str(XTianqiSkills.spec(6913).desc).contains("物理攻击×2.5")
		and str(XTianqiSkills.spec(3517).desc).contains("物理攻击×2.4") and str(XTianqiSkills.spec(10006).desc).contains("魔法攻击×3")
		and str(XTianqiSkills.spec(10007).desc).contains("魔法攻击×2.5") and str(XTianqiSkills.spec(5670).desc).contains("生命上限1%") and str(XTianqiSkills.spec(10292).desc).contains("×3%"), [XTianqiSkills.spec(10008).desc, XTianqiSkills.spec(10292).desc])


func _sorted(a: Array) -> Array:
	var b := a.duplicate()
	b.sort()
	return b


func _traits() -> void:
	var s := _tq_state([ZHUXIAN])
	var a: XActor = s.actor(ZHUXIAN)
	XTianqiSkills.reload_table()
	var on := _trait_val(a, 21, 2)
	XTianqiBase.TUNE_T838A = false
	XTianqiSkills.reload_table()
	var off := _trait_val(a, 21, 2)
	XTianqiBase.TUNE_T838A = true
	XTianqiSkills.reload_table()
	var raw := -1.0
	for t in XDB.rec("Actors", ZHUXIAN).get("traits", []):
		if int(t.code) == 21 and int(t.dataId) == 2:
			raw = float(t.value)
	_check("zhuxian_atk_trait", is_equal_approx(on, 1.6) and is_equal_approx(off, raw) and raw > 1.6, [on, off, raw])
	_check("zhuxian_db_untouched", is_equal_approx(raw, 3.0), raw)  # 原表不改，只在启封视图里换


func _ledger() -> void:
	var s := _tq_state()
	var a := s.actor(s.battle_slots[0])
	var cap := XTianqiLedger.split_cap_line("equip", "element_pct")
	_check("equip_elem_cap_30", is_equal_approx(cap, 0.3), cap)
	var cache: Dictionary = a.passive_cache().duplicate(true)
	cache.bySource.elementAmplify[1] = {"equip": 2.0, "orb": 0.2}
	var frame := {"normalAdd": 0.0, "finalAdd": 0.0, "criticalAdd": 0.0, "elementAdd": {}}
	XTianqiLedger.apply_nine_cap({}, a, frame, cache, {})
	var panel := XTianqiLedger.equip_element_panel_cut(a, cache)
	_check("equip_elem_panel_matches_damage", is_equal_approx(float(panel.get(1, 0.0)), 1.7)
		and is_equal_approx(float(frame.splitCap.equip.element[1]), 1.7), [panel, frame.splitCap])
	XTianqiLedger.EQUIP_ELEM_CAP = false
	var off := XTianqiLedger.equip_element_panel_cut(a, cache)
	XTianqiLedger.EQUIP_ELEM_CAP = true
	_check("equip_elem_panel_rollback", off.is_empty(), off)


func _zhige() -> void:
	var s := _tq_state()
	var a: XActor = s.actor(s.battle_slots[0])
	var b: XActor = s.actor(s.battle_slots[1])
	_wear(a, {"kind": "weapon", "seal": "hong", "key": "zhige"})
	_wear(b, {"kind": "weapon", "seal": "hong", "key": "dadaokuofu"})
	var fa := XTianqiQiyinEffects.fold(XTianqiQiyinEffects.gear_effects(a))
	var fb := XTianqiQiyinEffects.fold(XTianqiQiyinEffects.gear_effects(b))
	_check("zhige.on", int(fa.get("hit_count_burst", {}).get("bonus_hits", -1)) == 1 and not fa.has("extra_hits")
		and int(fa.get("combo_hit_ramp_pct", {}).get("value", -1)) == 1, fa.keys())
	_check("zhige.other_hong_untouched", int(fb.get("extra_hits", {}).get("value", 0)) == 1 and int(fb.get("combo_hit_ramp_pct", {}).get("value", 0)) == 5, fb.keys())
	_wear(b, {"kind": "weapon", "seal": "mo", "key": "buliwenzi", "unique": "zhige"})
	var borrowed := XTianqiQiyinEffects.fold(XTianqiQiyinEffects.gear_effects(b))
	# D481：不立文字刻入的止戈同样补 1 段，跟同一个开关回退；卡面、旧档说明一起
	XTianqiQiyinEquip.describe(b.equips[0])
	var e_on := str(b.equips[0].description)
	XTianqiQiyinEffects.ZHIGE_T838 = false
	var borrowed_off := XTianqiQiyinEffects.fold(XTianqiQiyinEffects.gear_effects(b))
	var ref_off := XTianqiQiyinEquip.refresh_zhige(s)
	var e_off := str(b.equips[0].description)
	XTianqiQiyinEffects.ZHIGE_T838 = true
	var ref_on := XTianqiQiyinEquip.refresh_zhige(s)
	_check("zhige.engraved", int(borrowed.get("hit_count_burst", {}).get("bonus_hits", -1)) == 1 and int(borrowed_off.get("hit_count_burst", {}).get("bonus_hits", -1)) == 5)
	_check("zhige.engraved_card", e_on.contains("各补 1 段") and e_off.contains("各补 5 段") and ref_off >= 1 and ref_on >= 1 and str(b.equips[0].description) == e_on, [e_on, e_off])
	_wear(b, {"kind": "weapon", "seal": "mo", "key": "buliwenzi", "unique": "dadaokuofu"})
	XTianqiQiyinEquip.describe(b.equips[0])
	var other_on := [XTianqiQiyinEffects.gear_effects(b), str(b.equips[0].description)]
	XTianqiQiyinEffects.ZHIGE_T838 = false
	XTianqiQiyinEquip.describe(b.equips[0])
	_check("zhige.engraved_other_untouched", other_on == [XTianqiQiyinEffects.gear_effects(b), str(b.equips[0].description)])
	XTianqiQiyinEffects.ZHIGE_T838 = true
	XTianqiQiyinEquip.describe(a.equips[0])
	var d_on := str(a.equips[0].description)
	XTianqiQiyinEffects.ZHIGE_T838 = false
	var fa2 := XTianqiQiyinEffects.fold(XTianqiQiyinEffects.gear_effects(a))
	XTianqiQiyinEquip.describe(a.equips[0])
	var d_off := str(a.equips[0].description)
	XTianqiQiyinEffects.ZHIGE_T838 = true
	_check("zhige.off", int(fa2.get("hit_count_burst", {}).get("bonus_hits", -1)) == 5 and fa2.has("extra_hits") and int(fa2.combo_hit_ramp_pct.value) == 5, fa2.keys())
	_check("zhige.card", d_on.contains("各补 1 段") and d_on.contains("+1%") and not d_on.contains("攻击次数 +1") and d_off.contains("攻击次数 +1"), [d_on, d_off])
	# 读档重写：关掉开关后存档里的说明按旧文重写，再开回来又回新文；幂等
	XTianqiQiyinEquip.describe(a.equips[0])  # 先回到新文
	s.gear.append(a.equips[0].duplicate(true))
	XTianqiQiyinEffects.ZHIGE_T838 = false
	var n_off := XTianqiQiyinEquip.refresh_zhige(s)
	XTianqiQiyinEffects.ZHIGE_T838 = true
	var n_on := XTianqiQiyinEquip.refresh_zhige(s)
	var n_again := XTianqiQiyinEquip.refresh_zhige(s)
	_check("zhige.refresh", n_off >= 1 and n_on >= 1 and n_again == 0 and str(s.gear[-1].description).contains("各补 1 段"), [n_off, n_on, n_again])


func _wear(a: XActor, m: Dictionary) -> void:
	a.keep_unequippable = true
	var inst := XGear.create("weapon", 1826, XState.current)
	XTianqiQiyinEffects.mark(inst, m)
	a.equips[0] = inst
	a.param_mark_dirty()
	a.param_refresh()


func _breaker() -> void:
	var s := _tq_state()
	var a: XActor = s.actor(s.battle_slots[0])
	a.keep_unequippable = true
	var dun := XTianqiBreaker.make("dunfeng", "kaifeng", s) if XTianqiBreaker.data().get("stages", {}).has("kaifeng") else {}
	if dun.is_empty():
		for st in XTianqiBreaker.data().get("stages", {}).keys():
			dun = XTianqiBreaker.make("dunfeng", str(st), s)
			if not dun.is_empty():
				break
	a.equips[0] = dun
	var on := int(XTianqiBreaker.fx(a, "crit_to_dmg").get("max", -1))
	XTianqiBreaker.DUNFENG_CRIT_CAP = false
	var off := int(XTianqiBreaker.fx(a, "crit_to_dmg").get("max", -1))
	XTianqiBreaker.DUNFENG_CRIT_CAP = true
	_check("dunfeng.cap", on == 15 and off == 25, [on, off])
	_check("dunfeng.card", str(dun.get("description", "")).contains("上限 +15%"), dun.get("description"))
	var zf := XTianqiBreaker.make("zhanfeng", str(XTianqiBreaker.stage_of(dun)), s)
	_check("zhanfeng.card", str(zf.get("description", "")).contains("多打的这一下伤害减半"), zf.get("description"))
	s.gear.append(zf)
	XTianqiBreaker.ZHANFENG_HALF_HIT = false
	XTianqiBreaker.DUNFENG_CRIT_CAP = false
	var n_off := XTianqiBreaker.refresh_desc(s)
	var old_desc := str(zf.description)
	XTianqiBreaker.ZHANFENG_HALF_HIT = true
	XTianqiBreaker.DUNFENG_CRIT_CAP = true
	var n_on := XTianqiBreaker.refresh_desc(s)
	var n_again := XTianqiBreaker.refresh_desc(s)
	_check("breaker.refresh", n_off >= 2 and n_on >= 2 and n_again == 0 and not old_desc.contains("减半") and str(zf.description).contains("减半"), [n_off, n_on, n_again])
	# 沉铁剑等别的破印兵器同名效果不动
	var others := []
	for w in XTianqiBreaker.all_weapons():
		if str(w.key) == "dunfeng":
			continue
		for f in w.get("effects", []):
			if str(f.code) == "crit_to_dmg":
				others.append(int(f.get("max", 0)))
	_check("breaker.others_untouched", not others.is_empty() and others.all(func(x): return x == 25), others)


func _gojo() -> void:
	var s := _tq_state([XGojo.ACTOR])
	var a: XActor = s.actor(XGojo.ACTOR)
	a.change_level(99)
	var wt := a.traits_set(51)
	var looks := a.data().duplicate(true)
	var staff := {}
	for w in XDB.table("Weapons"):
		if w is Dictionary and int(w.get("wtypeId", 0)) == XGojo.STAFF_WTYPE and str(w.get("name", "")) != "":
			staff = XGear.template("weapon", int(w.id))
			if not staff.is_empty() and a.can_equip(staff):
				break
	var keys := {}
	for t in XTianqiQiyinGear.weapon_types():
		keys[str(t.key)] = int(t.wtype_id)
	_check("gojo.staff_on", wt.has(XGojo.STAFF_WTYPE) and wt.has(keys.get("dagger", -1)) and wt.has(keys.get("katana", -1)) and not staff.is_empty() and a.can_equip(staff), wt)
	var w142: Array = XDB.rec("Classes", int(XDB.rec("Actors", 142).classId)).get("traits", []).filter(func(t): return int(t.code) == 51).map(func(t): return int(t.dataId))
	XGojo.STAFF = false
	a.param_mark_dirty()
	var wt_off := a.traits_set(51)
	var w142_off: Array = XDB.rec("Classes", int(XDB.rec("Actors", 142).classId)).get("traits", []).filter(func(t): return int(t.code) == 51).map(func(t): return int(t.dataId))
	XGojo.STAFF = true
	a.param_mark_dirty()
	_check("gojo.equipment_filter", XEquipment.fits(a, 0, staff))
	_check("gojo.random_gear_filter", XTianqiDrop._wearable(s, [2, int(staff.base)], [a]))
	_check("gojo.looks_unchanged", looks == a.data()
		and str(looks.battlerName) == "Codex_Gojo_SV" and str(looks.faceName) == "Codex_Gojo_Face"
		and str(looks.characterName) == "$Codex_Gojo_Walk")
	_check("gojo.staff_off", not wt_off.has(XGojo.STAFF_WTYPE) and wt_off.has(keys.get("dagger", -1)), wt_off)
	_check("gojo.142_untouched", w142 == w142_off and not w142.has(XGojo.STAFF_WTYPE), w142)


## P2-1：状态页「掌握」、旧图鉴、新图鉴都列法杖；关开关、西游档不列
func _gojo_pages() -> void:
	var staff := str(XDB.system().weaponTypes[XGojo.STAFF_WTYPE])
	var seen := func(a: XActor) -> Array:
		var st := JSON.stringify(XStatusPage._mastery_ops(a, 700.0)).contains(staff)
		var bk: Dictionary = XSkinBookPage.actor_info(XGojo.ACTOR)
		return [st, JSON.stringify(XActorBook.status_ops(XGojo.ACTOR, func(_t, _s = 28): return 100.0)).contains(staff), bk.get("weapons", []).has(staff)]
	var s := _tq_state([XGojo.ACTOR])
	var a: XActor = s.actor(XGojo.ACTOR)
	var on: Array = seen.call(a)
	XGojo.STAFF = false
	var off: Array = seen.call(a)
	XGojo.STAFF = true
	_check("gojo.pages_on", on == [true, true, true], on)
	_check("gojo.pages_off", off == [false, false, false], off)
	_west_state()
	var g := XActor.new().setup(XGojo.ACTOR)
	_check("gojo.pages_west", XTianqiSkills.mastery_traits(g, g.class_data().get("traits", [])) == g.class_data().get("traits", []) and not JSON.stringify(XStatusPage._mastery_ops(g, 700.0)).contains(staff))
	var body := []
	for id in [117, 156]:  # 本体带武器类型的两人：西游档页面照旧只列职业特性
		var w := XActor.new().setup(id)
		body.append(XTianqiSkills.mastery_traits(w, w.class_data().get("traits", [])) == w.class_data().get("traits", []))
	_check("west.mastery_unchanged", body == [true, true], body)


class _Host:
	var asked := []
	var picks := []
	func show_text_with_choices(_f, _i, lines, _labels, _cancel) -> int:
		asked.append(str(lines[0]))
		return picks.pop_front() if not picks.is_empty() else -1
	func show_text(_f, _i, lines) -> void:
		asked.append(str(lines[0]))


## P2-2：试锋胚铸造预览写改过的说明
func _craft_preview() -> void:
	var got := {}
	for key in ["zhanfeng", "dunfeng"]:
		var s := _tq_state()
		var w := XTianqiBreaker.weapon(key)
		var d := int(w.direction)
		var h := _Host.new()
		h.picks = [d - 1, XTianqiBreaker.weapons_by_direction(d).find_custom(func(x): return str(x.key) == key), 1, -1, -1, -1]
		XTianqiSecrets._run_ev54_breaker_craft(h, s, "", 0, "测试")
		got[key] = "".join(h.asked)
	_check("craft.preview", str(got.zhanfeng).contains("减半") and str(got.dunfeng).contains("上限 +15%") and not str(got.dunfeng).contains("上限 +25%"), got)


## P3-1：普通仓库、星级仓库里的旧说明也刷新；P3-3：切档清芙空／咩咩子缓存
func _warehouses() -> void:
	var s := _tq_state()
	var mk := func() -> Array:
		XTianqiBreaker.ZHANFENG_HALF_HIT = false
		XTianqiBreaker.DUNFENG_CRIT_CAP = false
		XTianqiQiyinEffects.ZHIGE_T838 = false
		var out := [XTianqiBreaker.make("zhanfeng", "seal", s), XTianqiBreaker.make("dunfeng", "seal", s)]
		for m in [{"kind": "weapon", "seal": "hong", "key": "zhige"}, {"kind": "weapon", "seal": "mo", "key": "buliwenzi", "unique": "zhige"}]:
			var it := XGear.create("weapon", 1826, s)
			XTianqiQiyinEffects.mark(it, m)
			XTianqiQiyinEquip.describe(it)
			out.append(it)
		XTianqiBreaker.ZHANFENG_HALF_HIT = true
		XTianqiBreaker.DUNFENG_CRIT_CAP = true
		XTianqiQiyinEffects.ZHIGE_T838 = true
		return out
	var fresh := func(l: Array) -> Array:
		return [str(l[0].description).contains("减半"), str(l[1].description).contains("上限 +15%"), str(l[2].description).contains("各补 1 段"), str(l[3].description).contains("各补 1 段")]
	var old: Array = mk.call()
	_check("wh.old_text", fresh.call(old) == [false, false, false, false], old.map(func(x): return x.description))
	XWarehouse.create(s, "<仓库:999>")
	s.warehouses["仓库"].items.weapon = old
	XTianqiSave.after_load(s)
	_check("wh.normal", fresh.call(old) == [true, true, true, true], fresh.call(old))
	_check("wh.idempotent", XTianqiBreaker.refresh_desc(s) + XTianqiQiyinEquip.refresh_zhige(s) == 0)
	var keep := XStarWarehouse.path_override
	XStarWarehouse.path_override = OS.get_cache_dir().path_join("t838_star_%d.json" % OS.get_process_id())
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse.ensure_loaded()
	var star: Array = mk.call()
	XStarWarehouse._gear = star
	XStarWarehouse.after_load(s, "")
	_check("wh.star", fresh.call(star) == [true, true, true, true], fresh.call(star))
	var star2: Array = mk.call()
	XStarWarehouse._gear = star2
	_west_state()
	XStarWarehouse.withdrawable_gear()
	_check("wh.star_west_untouched", fresh.call(star2) == [false, false, false, false])
	XState.current = s
	XStarWarehouse.withdrawable_gear()
	_check("wh.star_list", fresh.call(star2) == [true, true, true, true], fresh.call(star2))
	XStarWarehouse._gear = []
	XStarWarehouse.path_override = keep
	XStarWarehouse._loaded_path = "<unloaded>"
	XTianqiFukong._skill_cache[-838] = {}
	XTianqiFukong._actor_cache[-838] = []
	XState._become_current(_tq_state())
	_check("switch.fukong_cache_cleared", not XTianqiFukong._skill_cache.has(-838) and not XTianqiFukong._actor_cache.has(-838))


func _west() -> void:
	var s := _west_state()
	# 西游档：技能、角色特性都不走启封表（卡总开关跟 XTianqi.active）；开关开关两边逐字一样
	var ids := A_SKILLS + B_SKILLS
	var on := ids.map(func(k): return JSON.stringify(XDB.rec("Skills", int(k))))
	s.add_actor(ZHUXIAN)
	var a: XActor = s.actor(ZHUXIAN)
	var tv_on := _trait_val(a, 21, 2)
	var atk_on = a.param(2) if a != null else -1
	XTianqiBase.TUNE_T838A = false
	XTianqiBase.TUNE_T838B = false
	XTianqiSkills.reload_table()
	var off := ids.map(func(k): return JSON.stringify(XDB.rec("Skills", int(k))))
	a.param_mark_dirty()
	var tv_off := _trait_val(a, 21, 2)
	var atk_off = a.param(2) if a != null else -1
	XTianqiBase.TUNE_T838A = true
	XTianqiBase.TUNE_T838B = true
	XTianqiSkills.reload_table()
	_check("west.skills_unchanged", on == off, "")
	_check("west.zhuxian_unchanged", is_equal_approx(tv_on, 3.0) and tv_on == tv_off and atk_on == atk_off, [tv_on, tv_off, atk_on, atk_off])
	_check("west.equip_elem_panel_unchanged", XTianqiLedger.equip_element_panel_cut(a, a.passive_cache()).is_empty())
	_check("west.refresh_noop", XTianqiQiyinEquip.refresh_zhige(s) == 0 and XTianqiBreaker.refresh_desc(s) == 0)
	_check("west.no_gojo", XGojo.hidden(XGojo.ACTOR))
	var g := XActor.new().setup(XGojo.ACTOR)
	_check("west.no_staff_trait", not g.traits_set(51).has(XGojo.STAFF_WTYPE))
	_check("west.miemiezi_untouched", XTianqiMiemiezi.dive_mult() == 1.0)
