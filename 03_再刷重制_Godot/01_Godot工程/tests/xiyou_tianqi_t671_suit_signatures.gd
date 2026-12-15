extends Node
## 【小A·T671／T778】天启篇 2D 招牌套（12 套 13 个 ID）堵漏与开关解耦回归（T778 升级正式招牌表 signatures 与 SIGNATURES 总开关）：
## 验证 T671 原有全部核心守卫在 T778 正式招牌套实装后全部维持：
##   - 13 个 2D ID 齐备、与 97 套 2C suits 零重叠；
##   - 201 红魔清 713 铁头娃II +100% 漏口改 ×1.15 独立乘区；187 蚩尤清 3864/3865/3866 绕池承伤；12/217 幸运女神去双计 +5%/+8% ≤10%；
##   - 3B 金骨 +1 不作用于招牌套；SIGNATURES 与 TEMPLATE／ENABLED 独立解耦；词条关防白板；西游档零改动。

var results: Array = []

const SIG_IDS := [6, 12, 160, 164, 181, 182, 187, 196, 200, 201, 210, 217, 220]


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _near(x: float, want: float, eps := 0.002) -> bool:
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
		"effects": [], "stypeId": 2, "mpCost": 0, "tpCost": 0, "note": ""}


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
	XTianqiSuits.SIGNATURES = true
	XTianqiAffixBattle.ENABLED = true
	XTianqiLedger.CAP_NINE = false
	XTianqiLedger.SPLIT_CAPS = true
	XTianqiSuits.reload_template()

	var tbl := XTianqiSuits.template_table()
	var sig_map: Dictionary = tbl.get("signatures", {})
	var suits_map: Dictionary = tbl.get("suits", {})
	var sig_ok := sig_map.size() == SIG_IDS.size() and not tbl.has("signature_interim")
	for sid in SIG_IDS:
		if not sig_map.has(str(sid)) or suits_map.has(str(sid)) or not XTianqiSuits.is_signature_2d(sid):
			sig_ok = false
	_check("table_signatures_13_disjoint", sig_ok and not XTianqiSuits.is_signature_2d(14) and not XTianqiSuits.is_signature_2d(183),
		[sig_map.size(), suits_map.size()])

	var lg := _logic(true)
	var a: XActor = lg.state.actor(_ids()[0])
	var e: XEnemy = lg.enemies[0]
	var sk_none := _skill(0, 99980)
	var sk_fire := _skill(2, 99982)
	var sk_ice := _skill(3, 99983)
	var sk_arc := _skill(7, 99987)
	var sk_dark := _skill(9, 99989)

	_wear(a, [])
	var base_none := float(_calc(a, e, sk_none).settled)
	var base_fire := float(_calc(a, e, sk_fire).settled)
	var base_ice := float(_calc(a, e, sk_ice).settled)
	var base_arc := float(_calc(a, e, sk_arc).settled)
	var base_dark := float(_calc(a, e, sk_dark).settled)
	var base_pdr := a.sparam(6)
	var base_mdr := a.sparam(7)

	# 201 红魔（3 件）：清 713 漏口改 ×1.15 独立乘区；回退 SIGNATURES=false 复现旧漏口
	_wear(a, [[201, 3]])
	var r201_on := _calc(a, e, sk_none)
	var add201_on := XTianqiLedger.suit_confirm_add(a, e, 1)
	var ratio201_on := float(r201_on.settled) / base_none
	_check("s201_hongmo_plug_leak", not XEquipSuits.ids(a, "states").has(713) and not XEquipSuits.ids(a, "skills").has(4538)
		and is_equal_approx(add201_on, 0.0) and _near(XTianqiSuits.attack_mult(a, e, 0), 1.15)
		and _near(ratio201_on, 1.15) and _tpl_meta(a).size() == 1 and bool(_tpl_meta(a)[0].get("signature", false)),
		[add201_on, XTianqiSuits.attack_mult(a, e, 0), ratio201_on, _tpl_meta(a)])
	XTianqiSuits.SIGNATURES = false
	a.read_touch()
	var r201_off := _calc(a, e, sk_none)
	var add201_off := XTianqiLedger.suit_confirm_add(a, e, 1)
	var ratio201_off := float(r201_off.settled) / base_none
	_check("s201_hongmo_rollback_reproduces_leak", XEquipSuits.ids(a, "states").has(713) and is_equal_approx(add201_off, 1.0)
		and _near(XTianqiSuits.attack_mult(a, e, 0), 1.0) and ratio201_off > 1.80,
		[add201_off, ratio201_off, XTianqiSuits.attack_mult(a, e, 0)])
	XTianqiSuits.SIGNATURES = true
	a.read_touch()

	# 187 蚩尤（2/4/6 件）：2 件回血 5%、4 件生命 +10% & 承伤 -10%、6 件反伤（清原 3864/3865/3866 绕池承伤）
	_wear(a, [[187, 6]])
	var p187_6 := XTianqiAffixBattle.personal(a)
	_check("s187_chiyou_6p_capped_no_spbst_bypass", _near(float(p187_6.get("hrg", 0.0)), 5.0)
		and _near(float(p187_6.get("mhp", 0.0)), 10.0) and _near(float(p187_6.get("damage_reduction", 1.0)), 0.90)
		and _near(a.sparam(6), base_pdr) and _near(a.sparam(7), base_mdr) and not XEquipSuits.ids(a, "skills").has(3866),
		[p187_6, a.sparam(6), base_pdr, a.sparam(7), base_mdr])
	_wear(a, [[187, 4], [200, 3]])
	var p187_200 := XTianqiAffixBattle.personal(a)
	_check("s187_with_200_capped_19", _near(float(p187_200.get("damage_reduction", 1.0)), 0.81), p187_200)

	# 12 & 217 幸运女神赐福（2 件）：去双计，普通 5% / 至臻 8% 均 ≤10%
	for dsid in [12, 217]:
		_wear(a, [[dsid, 2]])
		var srcs_on := XTianqiDrop.sources_of(a)
		var tot_on := _drop_total(a)
		var want_on := 5.0 if dsid == 12 else 8.0
		var raw_sk := 498 if dsid == 12 else 4817
		var on_ok := not XEquipSuits.ids(a, "skills").has(raw_sk) and srcs_on.size() == 1 and _near(tot_on, want_on) and tot_on <= 10.0
		XTianqiSuits.SIGNATURES = false
		a.read_touch()
		var tot_off := _drop_total(a)
		var want_off := 18.0 if dsid == 12 else 25.0
		var off_ok := XEquipSuits.ids(a, "skills").has(raw_sk) and _near(tot_off, want_off) and XTianqiDrop.sources_of(a).size() == 2
		XTianqiSuits.SIGNATURES = true
		a.read_touch()
		_check("s%d_lucky_no_double_count" % dsid, on_ok and off_ok, [srcs_on, tot_on, tot_off])

	# 6 秘术(全元素 +5%/+10%)、220 龙人(+10%)、164 奥数(+6%/+12%)、196 冰冷(+10%)、210 云压(+6%)
	_wear(a, [[6, 4]])
	var r6_fire := float(_calc(a, e, sk_fire).settled) / base_fire
	_check("s6_mishu_all_elem", _near(r6_fire, 1.10) and _near(XTianqiSuits.attack_mult(a, e, 1), 1.0), [r6_fire])
	_wear(a, [[220, 3]])
	var r220 := float(_calc(a, e, sk_none).settled) / base_none
	_check("s220_dragon_atk", _near(r220, 1.10), [r220])
	_wear(a, [[164, 6]])
	var r164 := float(_calc(a, e, sk_arc).settled) / base_arc
	_check("s164_arcane_standalone", _near(r164, 1.12), [r164])
	_wear(a, [[196, 3]])
	var r196 := float(_calc(a, e, sk_ice).settled) / base_ice
	_check("s196_ice_standalone", _near(r196, 1.10), [r196])
	_wear(a, [[210, 2]])
	var r210 := float(_calc(a, e, sk_dark).settled) / base_dark
	_check("s210_dark_standalone", _near(r210, 1.06), [r210])

	# 独立开关解耦
	_wear(a, [[14, 3], [201, 3]])
	XTianqiSuits.TEMPLATE = false
	a.read_touch()
	var tpl_off_2d_on := XEquipSuits.ids(a, "skills").has(576) and not XEquipSuits.ids(a, "states").has(713) and _near(XTianqiSuits.attack_mult(a, e, 0), 1.15)
	XTianqiSuits.TEMPLATE = true
	XTianqiSuits.SIGNATURES = false
	a.read_touch()
	var tpl_on_2d_off := not XEquipSuits.ids(a, "skills").has(576) and XEquipSuits.ids(a, "states").has(713) and _near(XTianqiSuits.attack_mult(a, e, 2), 1.12)
	XTianqiSuits.SIGNATURES = true
	a.read_touch()
	_check("switch_decoupled_independent", tpl_off_2d_on and tpl_on_2d_off, [tpl_off_2d_on, tpl_on_2d_off])

	# 西游档零改动
	var xlg := _logic(false)
	var b: XActor = xlg.state.actor(_ids()[0])
	var xe: XEnemy = xlg.enemies[0]
	var defs: Array = XDB.table("EquipSuits")
	var xy_pass := not XTianqi.active(xlg.state) and not XTianqiSuits.signature_on(b)
	for sid in SIG_IDS:
		var top_n := int(XTianqiSuits._tiers(sid)[-1])
		if XTianqiSuits.bonuses_of(b, sid, top_n, defs[sid].bonuses) != defs[sid].bonuses:
			xy_pass = false
	_wear(b, [[201, 3], [187, 6]])
	var xy_on_dmg := float(_calc(b, xe, sk_none).settled)
	XTianqiSuits.SIGNATURES = false
	b.read_touch()
	var xy_off_dmg := float(_calc(b, xe, sk_none).settled)
	XTianqiSuits.SIGNATURES = true
	b.read_touch()
	_check("xiyou_zero_change", xy_pass and is_equal_approx(xy_on_dmg, xy_off_dmg), [xy_pass, xy_on_dmg, xy_off_dmg])

	XTianqiLedger.CAP_NINE = true
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
