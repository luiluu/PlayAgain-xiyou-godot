extends Node
## 【小A·T671】天启篇 2D 招牌套（9 个 ID）过渡接管机制专项（协调 12-09 批复方案 A）：
## 一、表结构：suit_template.json signature_interim 覆盖全部 9 个 2D ID（6/12/164/187/196/201/210/217/220），与 2C suits（101 套）零重叠。
## 二、逐套堵漏（拆旧顶 CAP_NINE=false, SPLIT_CAPS=true 下实测）：
##     - 201 红魔（3 件）：清状态 713 铁头娃II（+100% 终伤漏口归 0），改攻·伤害独立乘 ×1.10；
##     - 187 蚩尤（2/4/6 件每档一类）：清 3864/3865/3866 与 passiveSPBST6/7 −25% 绕池承伤，改 2 件回血 5%／4 件生命 +10%／6 件减承伤 −15%（同穿 81 封 −19%）；
##     - 12/217 幸运女神赐福（2 件）：清技能 498/4817 双计（+18%/+25%），改掉率模板单条 ≤10%；
##     - 6 秘术绸缎、164 奥数璀璨、196 冰冷、210 云压、220 龙人传说：清旧技能漏进①②池，改对应攻类独立乘区；总账守卫 0 违规。
## 三、3B 金骨 +1 不作用于招牌套（2C 对照 36 王权吃金骨 2→3，2D 9 套均不吃金骨）。
## 四、独立回退开关 SIGNATURE_INTERIM 与 TEMPLATE／ENABLED 解耦，以及词条层关闭防白板。
## 五、西游档零改动（XTianqi.active 守卫，含 9 套逐套透传与伤害精确相等）。

var results: Array = []

const SIG_IDS := [6, 12, 164, 187, 196, 201, 210, 217, 220]


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _near(x: float, want: float, eps := 0.001) -> bool:
	return absf(x - want) <= eps


func _ids() -> Array:
	return XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))


func _logic(tianqi := true) -> XBattleLogic:
	var w := _ids()
	var lineup := [w[0], w[1], w[2], w[3], w[4]]
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", lineup)
		XTianqi.take_pending()
	else:
		s = XState.new()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	for id in lineup:
		s.actor(id).recover_all()
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	return lg


func _piece(sid: int, lv := 70) -> Dictionary:
	return {"kind": "armor", "name": "测试2D件%d" % sid, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3,
		"meta": {"req_level": str(lv)}, "equipment": {"suits": [sid]}}


func _wear(a: XActor, list: Array) -> void:
	a.keep_unequippable = true
	var items := []
	for row in list:
		for i in int(row[1]):
			items.append(_piece(int(row[0]), int(row[2]) if row.size() > 2 else 70))
	for i in range(a.equips.size()):
		a.equips[i] = {}
	for i in range(items.size()):
		if i + 1 < a.equips.size():
			a.equips[i + 1] = items[i]
		else:
			a.equips.append(items[i])
	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()


func _skill(element := 0, id := 99981) -> Dictionary:
	return {"id": id, "scope": 1, "hitType": 2, "damage": {"type": 1, "elementId": element, "critical": false, "variance": 0, "formula": "10000"},
		"effects": [], "stypeId": 1, "mpCost": 0, "tpCost": 0, "note": ""}


func _calc(a: XActor, target: XBattler, skill: Dictionary) -> Dictionary:
	return XDamage.calculate(skill, a, target, {"critical": false, "variance": false, "rawValue": 10000.0})


func _drop_total(a: XActor) -> float:
	var sum := 0.0
	for src in XTianqiDrop.sources_of(a):
		sum += float(src.value)
	return sum


func _tpl_meta(a: XActor) -> Array:
	return XEquipSuits.active(a).filter(func(b): return b.has("tqTemplate")).map(func(b): return b.tqTemplate)


func _run() -> void:
	XMessageBox.auto = true
	seed(20261209)
	XTianqiSuits.ENABLED = true
	XTianqiSuits.TEMPLATE = true
	XTianqiSuits.ATTACK_STANDALONE = true
	XTianqiSuits.PER_TIER = true
	XTianqiSuits.SIGNATURE_INTERIM = true
	XTianqiAffixBattle.ENABLED = true
	XTianqiLedger.CAP_NINE = false
	XTianqiLedger.SPLIT_CAPS = true
	XTianqiSuits.reload_template()

	# 一、表结构：signature_interim 9 套齐备，与 2C suits 零重叠
	var tbl := XTianqiSuits.template_table()
	var sig_map: Dictionary = tbl.get("signature_interim", {})
	var suits_map: Dictionary = tbl.get("suits", {})
	var sig_ok := sig_map.size() == SIG_IDS.size()
	for sid in SIG_IDS:
		if not sig_map.has(str(sid)) or suits_map.has(str(sid)) or not XTianqiSuits.is_signature_2d(sid):
			sig_ok = false
	_check("table_signature_interim_9_disjoint", sig_ok and not XTianqiSuits.is_signature_2d(14) and not XTianqiSuits.is_signature_2d(183),
		[sig_map.keys(), suits_map.size()])

	var lg := _logic(true)
	var a: XActor = lg.state.actor(_ids()[0])
	var e: XEnemy = lg.enemies[0]
	var sk_none := _skill(0, 99980)
	var sk_ice := _skill(3, 99983)
	var sk_arc := _skill(7, 99987)
	var sk_dark := _skill(9, 99989)

	_wear(a, [])
	var base_none := float(_calc(a, e, sk_none).settled)
	var base_ice := float(_calc(a, e, sk_ice).settled)
	var base_arc := float(_calc(a, e, sk_arc).settled)
	var base_dark := float(_calc(a, e, sk_dark).settled)
	var base_pdr := a.sparam(6)
	var base_mdr := a.sparam(7)

	# 二、逐套堵漏（拆旧顶 CAP_NINE=false 下实测）
	# 2a. 201 红魔（3 件）：清状态 713（+100% 终伤漏口归 0），改攻·伤害独立乘 ×1.10
	_wear(a, [[201, 3]])
	var r201_on := _calc(a, e, sk_none)
	var add201_on := XTianqiLedger.suit_confirm_add(a, e, 1)
	var ratio201_on := float(r201_on.settled) / base_none
	_check("s201_hongmo_plug_leak", not XEquipSuits.ids(a, "states").has(713) and not XEquipSuits.ids(a, "skills").has(4538)
		and is_equal_approx(add201_on, 0.0) and _near(XTianqiSuits.attack_mult(a, e, 0), 1.10)
		and _near(ratio201_on, 1.10) and _tpl_meta(a).size() == 1 and bool(_tpl_meta(a)[0].get("signature_interim", false)),
		[add201_on, XTianqiSuits.attack_mult(a, e, 0), ratio201_on, _tpl_meta(a)])
	XTianqiSuits.SIGNATURE_INTERIM = false
	a.read_touch()
	var r201_off := _calc(a, e, sk_none)
	var add201_off := XTianqiLedger.suit_confirm_add(a, e, 1)
	var ratio201_off := float(r201_off.settled) / base_none
	_check("s201_hongmo_rollback_reproduces_leak", XEquipSuits.ids(a, "states").has(713) and is_equal_approx(add201_off, 1.0)
		and _near(XTianqiSuits.attack_mult(a, e, 0), 1.0) and ratio201_off > 1.80,
		[add201_off, ratio201_off, XTianqiSuits.attack_mult(a, e, 0)])
	XTianqiSuits.SIGNATURE_INTERIM = true
	a.read_touch()

	# 2b. 187 蚩尤（2/4/6 件每档一类）：堵住 4+6 累计 +25% 血与 passiveSPBST6/7 −23.5% 绕池承伤
	_wear(a, [[187, 2]])
	var p187_2 := XTianqiAffixBattle.personal(a)
	_check("s187_chiyou_2p_regen", _near(float(p187_2.get("hrg", 0.0)), 5.0) and not p187_2.has("mhp") and not p187_2.has("damage_reduction")
		and not XEquipSuits.ids(a, "skills").has(3864), p187_2)
	_wear(a, [[187, 4]])
	var p187_4 := XTianqiAffixBattle.personal(a)
	_check("s187_chiyou_4p_regen_hp", _near(float(p187_4.get("hrg", 0.0)), 5.0) and _near(float(p187_4.get("mhp", 0.0)), 10.0)
		and not p187_4.has("damage_reduction") and _near(a.sparam(6), base_pdr) and not XEquipSuits.ids(a, "skills").has(3865),
		[p187_4, a.sparam(6), base_pdr])
	_wear(a, [[187, 6]])
	var p187_6 := XTianqiAffixBattle.personal(a)
	_check("s187_chiyou_6p_capped_no_spbst_bypass", _near(float(p187_6.get("hrg", 0.0)), 5.0)
		and _near(float(p187_6.get("mhp", 0.0)), 10.0) and _near(float(p187_6.get("damage_reduction", 1.0)), 0.85)
		and _near(a.sparam(6), base_pdr) and _near(a.sparam(7), base_mdr) and not XEquipSuits.ids(a, "skills").has(3866),
		[p187_6, a.sparam(6), base_pdr, a.sparam(7), base_mdr])
	# 187（6 件 −15%）＋ 81（2 件 −5%）同穿受词条池两套上限封死在 0.81（−19%）
	_wear(a, [[187, 6], [81, 2]])
	var p187_81 := XTianqiAffixBattle.personal(a)
	_check("s187_with_81_capped_19", _near(float(p187_81.get("damage_reduction", 1.0)), 0.81), p187_81)
	# 回退 SIGNATURE_INTERIM=false 复现原 3865/3866 绕池承伤（sparam 6/7 降约 23.5%）
	_wear(a, [[187, 6]])
	XTianqiSuits.SIGNATURE_INTERIM = false
	a.read_touch()
	var rb187_pdr := a.sparam(6)
	_check("s187_rollback_spbst_returns", XEquipSuits.ids(a, "skills").has(3866) and rb187_pdr < base_pdr * 0.80,
		[rb187_pdr, base_pdr])
	XTianqiSuits.SIGNATURE_INTERIM = true
	a.read_touch()

	# 2c. 12 & 217 幸运女神赐福（2 件）：去双计，单条掉率 ≤10%（四阶 5.0%）
	for dsid in [12, 217]:
		_wear(a, [[dsid, 2]])
		var srcs_on := XTianqiDrop.sources_of(a)
		var tot_on := _drop_total(a)
		var raw_sk := 498 if dsid == 12 else 4817
		var on_ok := not XEquipSuits.ids(a, "skills").has(raw_sk) and srcs_on.size() == 1 and _near(tot_on, 5.0) and tot_on <= 10.0
		XTianqiSuits.SIGNATURE_INTERIM = false
		a.read_touch()
		var tot_off := _drop_total(a)
		var want_off := 18.0 if dsid == 12 else 25.0
		var off_ok := XEquipSuits.ids(a, "skills").has(raw_sk) and _near(tot_off, want_off) and XTianqiDrop.sources_of(a).size() == 2
		XTianqiSuits.SIGNATURE_INTERIM = true
		a.read_touch()
		_check("s%d_lucky_no_double_count" % dsid, on_ok and off_ok, [srcs_on, tot_on, tot_off])

	# 2d. 6 秘术绸缎（2/4 件 → atk_final ×1.05 / ×1.10）、220 龙人传说（3 件 → atk_final ×1.10）
	_wear(a, [[6, 2]])
	var m6_2 := XTianqiSuits.attack_mult(a, e, 0)
	_wear(a, [[6, 4]])
	var m6_4 := XTianqiSuits.attack_mult(a, e, 0)
	var r6_4 := float(_calc(a, e, sk_none).settled) / base_none
	_check("s6_mishu_atk_final", _near(m6_2, 1.05) and _near(m6_4, 1.10) and _near(r6_4, 1.10)
		and not XEquipSuits.ids(a, "skills").has(348) and not XEquipSuits.ids(a, "skills").has(349), [m6_2, m6_4, r6_4])

	_wear(a, [[220, 3]])
	var r220 := float(_calc(a, e, sk_none).settled) / base_none
	_check("s220_dragon_atk_final", _near(XTianqiSuits.attack_mult(a, e, 0), 1.10) and _near(r220, 1.10)
		and not XEquipSuits.ids(a, "skills").has(946), [XTianqiSuits.attack_mult(a, e, 0), r220])

	# 2e. 164 奥数璀璨（2/4/6 → atk_element:arcane ×1.06/×1.12/×1.20）、196 冰冷（3 → ice ×1.12）、210 云压（2 → dark ×1.06）
	_wear(a, [[164, 2]])
	var m164_2 := XTianqiSuits.attack_mult(a, e, 7)
	_wear(a, [[164, 4]])
	var m164_4 := XTianqiSuits.attack_mult(a, e, 7)
	_wear(a, [[164, 6]])
	var m164_6 := XTianqiSuits.attack_mult(a, e, 7)
	var r164_arc := float(_calc(a, e, sk_arc).settled) / base_arc
	var r164_none := float(_calc(a, e, sk_none).settled) / base_none
	_check("s164_arcane_standalone", _near(m164_2, 1.06) and _near(m164_4, 1.12) and _near(m164_6, 1.20)
		and _near(r164_arc, 1.20) and _near(r164_none, 1.0)
		and not XEquipSuits.ids(a, "skills").has(3607) and not XEquipSuits.ids(a, "skills").has(3608) and not XEquipSuits.ids(a, "skills").has(3609),
		[m164_2, m164_4, m164_6, r164_arc, r164_none])

	_wear(a, [[196, 3]])
	var r196_ice := float(_calc(a, e, sk_ice).settled) / base_ice
	var r196_none := float(_calc(a, e, sk_none).settled) / base_none
	_check("s196_ice_standalone", _near(XTianqiSuits.attack_mult(a, e, 3), 1.12) and _near(r196_ice, 1.12)
		and _near(r196_none, 1.0) and not XEquipSuits.ids(a, "skills").has(4533), [r196_ice, r196_none])

	_wear(a, [[210, 2]])
	var r210_dark := float(_calc(a, e, sk_dark).settled) / base_dark
	var r210_none := float(_calc(a, e, sk_none).settled) / base_none
	_check("s210_dark_standalone", _near(XTianqiSuits.attack_mult(a, e, 9), 1.06) and _near(r210_dark, 1.06)
		and _near(r210_none, 1.0) and not XEquipSuits.ids(a, "skills").has(4547), [r210_dark, r210_none])

	# 总账守卫零违规（穿 201 红魔 + 210 云压两套 2D 招牌过渡套实算伤害）
	_wear(a, [[201, 3], [210, 2]])
	var guard_was := XTianqiLedger.GUARD
	XTianqiLedger.GUARD = true
	XTianqiLedger.violations.clear()
	XTianqiLedger._reported.clear()
	var r_mix := _calc(a, e, sk_dark)
	var viols := XTianqiLedger.violations.duplicate()
	XTianqiLedger.GUARD = guard_was
	_check("ledger_guard_clean_on_2d_interim", viols.is_empty() and _near(float(r_mix.settled) / base_dark, 1.16),
		[viols, float(r_mix.settled) / base_dark])

	# 三、3B 金骨 +1 不作用于招牌套（2C 对照 36 王权 2→3 吃金骨，2D 均不吃）
	var saved_zq := a.zhenqi.duplicate(true)
	a.zhenqi["brand_realm"] = 2
	a.zhenqi["brand_branch"] = {"2": "jingu"}
	a.read_touch()
	_check("jingu_active_fixture", XTianqiBrandRealm.suit_piece_bonus(a) == 1, XTianqiBrandRealm.suit_piece_bonus(a))
	_wear(a, [[36, 2]])
	var c2_jingu := XTianqiSuits.attack_mult(a, e, 0)  # 2C 模板套吃金骨：2→3 件 ×1.10
	_wear(a, [[210, 2]])
	var s210_jingu := XTianqiSuits.attack_mult(a, e, 9)  # 2D 招牌不吃金骨：仍 2 件 ×1.06
	_wear(a, [[201, 3]])
	var s201_jingu := XTianqiSuits.attack_mult(a, e, 0)  # 仍 3 件 ×1.10（非 5 件 ×1.15）
	_wear(a, [[6, 4]])
	var s6_jingu := XTianqiSuits.attack_mult(a, e, 0)  # 仍 3 件档 ×1.10（非 5 件 ×1.15）
	_wear(a, [[187, 4]])
	var p187_jingu := XTianqiAffixBattle.personal(a)  # 仍只达 2+4 件，不出 6 件档 def_reduce
	_wear(a, [[12, 2]])
	var s12_jingu := _drop_total(a)  # 仍 2 件档 5.0%（非 3 件档 10.0%）
	a.zhenqi = saved_zq
	a.read_touch()
	_check("jingu_not_applied_to_2d_signatures", _near(c2_jingu, 1.10) and _near(s210_jingu, 1.06)
		and _near(s201_jingu, 1.10) and _near(s6_jingu, 1.10) and not p187_jingu.has("damage_reduction")
		and _near(s12_jingu, 5.0),
		[c2_jingu, s210_jingu, s201_jingu, s6_jingu, p187_jingu, s12_jingu])

	# 四、独立回退开关解耦（SIGNATURE_INTERIM 与 TEMPLATE／ENABLED 互不干扰）
	_wear(a, [[14, 3], [201, 3]])
	XTianqiSuits.TEMPLATE = false
	a.read_touch()
	var tpl_off_2d_on := XEquipSuits.ids(a, "skills").has(576) and not XEquipSuits.ids(a, "states").has(713) and _near(XTianqiSuits.attack_mult(a, e, 0), 1.10)
	XTianqiSuits.TEMPLATE = true
	XTianqiSuits.SIGNATURE_INTERIM = false
	a.read_touch()
	var tpl_on_2d_off := not XEquipSuits.ids(a, "skills").has(576) and XEquipSuits.ids(a, "states").has(713) and _near(XTianqiSuits.attack_mult(a, e, 2), 1.12)
	XTianqiSuits.SIGNATURE_INTERIM = true
	XTianqiSuits.ENABLED = false
	a.read_touch()
	_wear(a, [[201, 3], [210, 2], [220, 3]])
	var cap_off_2d_on := _tpl_meta(a).size() == 3 and _near(XTianqiSuits.attack_mult(a, e, 9), 1.26)
	XTianqiSuits.ENABLED = true
	a.read_touch()
	_check("switch_decoupled_independent", tpl_off_2d_on and tpl_on_2d_off and cap_off_2d_on,
		[tpl_off_2d_on, tpl_on_2d_off, cap_off_2d_on])

	# 词条层关闭时 187 防白板回退，201 与 12 仍走过渡接管
	XTianqiAffixBattle.ENABLED = false
	_wear(a, [[187, 6]])
	var s187_affix_off := XEquipSuits.ids(a, "skills").has(3866)
	_wear(a, [[201, 3], [12, 2]])
	var s201_12_affix_off := not XEquipSuits.ids(a, "states").has(713) and _near(XTianqiSuits.attack_mult(a, e, 0), 1.10) and _near(_drop_total(a), 5.0)
	XTianqiAffixBattle.ENABLED = true
	a.read_touch()
	_check("affix_off_no_blank_for_2d", s187_affix_off and s201_12_affix_off, [s187_affix_off, s201_12_affix_off])

	# 五、西游档零改动（XTianqi.active 守卫）
	var xlg := _logic(false)
	var b: XActor = xlg.state.actor(_ids()[0])
	var xe: XEnemy = xlg.enemies[0]
	var defs: Array = XDB.table("EquipSuits")
	var xy_pass := not XTianqi.active(xlg.state) and not XTianqiSuits.signature_interim_on(b)
	for sid in SIG_IDS:
		var top_n := int(XTianqiSuits._tiers(sid)[-1])
		if XTianqiSuits.bonuses_of(b, sid, top_n, defs[sid].bonuses) != defs[sid].bonuses:
			xy_pass = false
	_wear(b, [[201, 3], [187, 6]])
	var xy_on_dmg := float(_calc(b, xe, sk_none).settled)
	var xy_orig_ok := XEquipSuits.ids(b, "states").has(713) and XEquipSuits.ids(b, "skills").has(3866) and _near(XTianqiSuits.attack_mult(b, xe, 0), 1.0)
	XTianqiSuits.SIGNATURE_INTERIM = false
	b.read_touch()
	var xy_off_dmg := float(_calc(b, xe, sk_none).settled)
	XTianqiSuits.SIGNATURE_INTERIM = true
	b.read_touch()
	_check("xiyou_zero_change", xy_pass and xy_orig_ok and is_equal_approx(xy_on_dmg, xy_off_dmg),
		[xy_pass, xy_orig_ok, xy_on_dmg, xy_off_dmg])

	XTianqiLedger.CAP_NINE = true
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
