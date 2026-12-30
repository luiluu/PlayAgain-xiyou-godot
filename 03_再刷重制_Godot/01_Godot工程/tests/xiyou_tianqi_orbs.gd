extends Node
## 【cc·T518】天启篇宝珠新表（XTianqiOrbs，T013 2G）：
## 一、天启篇：18 族、五阶 3/5/6/8/10%（元素族）、1/2/3/5/6%（其余百分比行）；水风两族表外物品 3301～3310 读得到、能镶；
##     镶嵌照旧写原表数进装备（存档不改写），读装备（stat_equips、特性、元素增幅、总账 orb 桶）按新表；同族 3 颗上限连元素增幅一起算；
##     存读档后存档原文仍是原表数、读出来仍是新表；取下回到镶前；鉴定不出旧宝珠；怪物掉落、地图事件不再给旧宝珠（换残片）；
##     物品说明、插槽页显示新表效果。
## 二、西游档：配置、物品、地图、掉落、装备读数全部原样（同一对象）。
## 三、回退开关 TABLE＝false：天启篇也回原表。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const DAGGER := 972
const FIRE5 := 2956    # 炼狱火·神耀：原表 火焰伤害 +60%、魔法攻击 +30%
const WATER3 := 3303   # 深潮·明净（新）
const FRAG := 2531
var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


## 一把带 n 个武器宝珠孔的匕首
func _blade(s: XState, tag: String, n := 1) -> Dictionary:
	var g := XGear.create("weapon", DAGGER, s)
	g["instanceId"] = "t518_" + tag
	g["augmentSlots"] = []
	for i in n:
		g.augmentSlots.append(XOrbs.WEAPON_TYPE)
	XOrbs.ensure(g)
	return g


func _inlay(s: XState, g: Dictionary, id: int, slot := 0) -> String:
	s.gain_item(id, 1)
	return XOrbs.apply(g, XDB.rec("Items", id), slot, s)


func _mat_orb_trait(list: Array) -> Array:
	return list.filter(func(t): return t is Dictionary and t.has("_codexOrb") and int(t.code) == 21 and int(t.dataId) == 4).map(func(t): return snappedf(float(t.value), 0.0001))


func _amp(e: Dictionary, k: String) -> float:
	return snappedf(float(e.get("yep", {}).get("elementAmplify", {}).get(k, 0.0)), 0.0001)


## 把匕首戴到 1 号位成员武器槽，返回 [成员, 槽号]
func _wear(s: XState, g: Dictionary) -> Array:
	var a: XActor = s.members()[0]
	var slot := a.equip_slots().find(1)
	a.equips[slot] = g
	a.refresh_passive()
	a.param_mark_dirty()
	return [a, slot]


func _legacy_gifts(map: Dictionary) -> Array:
	var raw: Dictionary = XDB.table("CodexOrbs")
	var out := []
	for ev in map.get("events", []):
		if ev is Dictionary:
			for p in ev.get("pages", []):
				for c in p.get("list", []):
					if int(c.code) == 126 and raw.legacyRefund.has(str(int(c.parameters[0]))):
						out.append(int(c.parameters[0]))
	return out


func _run() -> void:
	seed(20261125)
	var kit := Kit.new("xiyou_tianqi_orbs")
	XTianqiOrbs.TABLE = true
	XTianqiOrbs.clear_cache()
	var s := Kit.new_game("jianxian")

	# ---- 一、天启篇 ----
	var cfg := XOrbs.config()
	_check("tq_18_families", cfg.families.size() == 18 and cfg.items.size() == 90, [cfg.families.size(), cfg.items.size()])
	_check("tq_no_legacy_identify", int(cfg.legacyShare) == 0)
	_check("tq_edge_r1", cfg.items["2947"].effects == ["物理伤害+3%", "物理攻击+1%"], cfg.items["2947"].effects)
	_check("tq_edge_r5", cfg.items["2951"].effects == ["物理伤害+10%", "物理攻击+6%"], cfg.items["2951"].effects)
	_check("tq_guard_r4", cfg.items["3000"].effects == ["物理防御+5%", "魔法防御+5%"], cfg.items["3000"].effects)
	_check("tq_heal_r3", cfg.items["2994"].effects[0] == "治疗效果+6%", cfg.items["2994"].effects)
	var ranks := []
	for r in 5:
		ranks.append(XTianqiOrbs.line_value("Element Amplify 2", r + 1))
		ranks.append(XTianqiOrbs.line_value("MAT", r + 1))
	_check("tq_rank_table", ranks == [3, 1, 5, 2, 6, 3, 8, 5, 10, 6], ranks)
	var w1 := XDB.rec("Items", 3301)
	var f5 := XDB.rec("Items", 3310)
	_check("tq_new_items", str(w1.get("name", "")) == str(cfg.families[16].name)
		and str(f5.get("name", "")) == str(cfg.families[17].name)
		and XOrbs.spec(3301) == {"family": 16, "rank": 1, "effects": ["水伤害+3%", "魔法攻击+1%", "魔法防御+1%"]}
		and XOrbs.spec(3310).family == 17 and XOrbs.slot_of(3310) == XOrbs.WEAPON_TYPE
		and XOrbs.parse(f5).attach.get(XOrbs.WEAPON_TYPE, []).has("Element Amplify 15: +10%"), [w1.get("name"), f5.get("name"), XOrbs.spec(3301)])
	_check("tq_new_item_refund", XOrbs.refund(3305) == 31 and XOrbs.is_orb_item(3306))
	var r1 := XDB.rec("Items", 2947)
	_check("tq_item_text", str(r1.note).contains("text=物理伤害+3% size=") and not str(r1.note).contains("text=物理伤害+10% size=")
		and str(r1.note).contains("Element Amplify 1: +10%") and str(r1.description).contains("\n物理伤害+3%\n物理攻击+1%\n"), r1.description)

	# 镶嵌：存档写原表、读按新表
	var g := _blade(s, "a")
	var base_amp := _amp(g, "2")
	_check("tq_inlay_ok", _inlay(s, g, FIRE5) == "")
	_check("tq_raw_unchanged", _mat_orb_trait(g.traits) == [1.3] and _amp(g, "2") == snappedf(base_amp + 0.6, 0.0001), [g.traits, _amp(g, "2")])
	var worn := _wear(s, g)
	var a: XActor = worn[0]
	var view: Dictionary = a.stat_equips().filter(func(e): return str(e.get("instanceId", "")) == "t518_a")[0]
	_check("tq_view_values", _mat_orb_trait(view.traits) == [1.06] and _amp(view, "2") == snappedf(base_amp + 0.1, 0.0001), [_mat_orb_trait(view.traits), _amp(view, "2")])
	_check("tq_all_traits", _mat_orb_trait(a.all_traits()) == [1.06], _mat_orb_trait(a.all_traits()))
	var ob_on := XDamage.own_bonus(a, 2)
	_check("tq_ledger_orb_bucket", XTianqiLedger.orb_amplify(view) == {"2": 0.1}, XTianqiLedger.orb_amplify(view))
	var rows := XGearDetail.socket_rows(g).map(func(r): return str(r[0]))
	_check("tq_socket_row", rows.any(func(t): return t.contains("火焰伤害+10%") and t.contains("魔法攻击+6%")), rows)

	# 存读档：存档原文仍是原表数，读回来仍按新表
	var back := kit.roundtrip()
	var a2: XActor = back.members()[0] if back != null else null
	var g2: Dictionary = a2.equips[worn[1]] if a2 != null else {}
	_check("tq_roundtrip_raw", _mat_orb_trait(g2.get("traits", [])) == [1.3] and _amp(g2, "2") == snappedf(base_amp + 0.6, 0.0001), [g2.get("traits"), _amp(g2, "2")])
	var view2: Array = a2.stat_equips().filter(func(e): return str(e.get("instanceId", "")) == "t518_a") if a2 != null else []
	_check("tq_roundtrip_view", view2.size() == 1 and _mat_orb_trait(view2[0].traits) == [1.06] and _amp(view2[0], "2") == snappedf(base_amp + 0.1, 0.0001))
	_check("tq_roundtrip_bonus", a2 != null and absf(XDamage.own_bonus(a2, 2) - ob_on) < 1e-9, [ob_on, XDamage.own_bonus(a2, 2) if a2 != null else null])
	s = back
	a = a2
	g = g2

	# 取下：回到镶前
	_check("tq_remove", XOrbs.apply(g, {}, 0, s) == "" and _mat_orb_trait(g.traits) == [] and _amp(g, "2") == base_amp and s.item_count(FIRE5) >= 1)

	# 水系新宝珠
	var gw := _blade(s, "w")
	_check("tq_water_inlay", _inlay(s, gw, WATER3) == "")
	var vw: Dictionary = XTianqiOrbs.views([gw])[0]
	_check("tq_water_view", _amp(vw, "14") == snappedf(_amp(gw, "14"), 0.0001) and _amp(vw, "14") >= 0.06 and _mat_orb_trait(vw.traits) == [1.03], [_amp(vw, "14"), vw.traits])

	# 同族 3 颗上限（元素增幅也算）：4 把各镶一颗烈焰·归真，只算阶高、靠前的 3 把
	var four := []
	for i in 4:
		var gi := _blade(s, "c%d" % i)
		_inlay(s, gi, FIRE5)
		four.append(gi)
	var vs := XTianqiOrbs.views(four)
	var amp_sum := 0.0
	for i in 4:
		amp_sum += _amp(vs[i], "2") - _amp(XGear.create("weapon", DAGGER, s), "2")
	_check("tq_cap_amp", absf(amp_sum - 0.3) < 1e-6, amp_sum)
	# 超上限那颗在视图里直接不给（核查 P1-2：不靠下游按身份剔）；前置深拷贝视图（特效吸取、技能重构改写）也一样
	_check("tq_cap_skip", _mat_orb_trait(vs[3].traits) == [] and [0, 1, 2].all(func(i): return _mat_orb_trait(vs[i].traits) == [1.06]),
		vs.map(func(e): return _mat_orb_trait(e.traits)))
	var deep := XTianqiOrbs.views([four[0], four[1], four[2], four[3].duplicate(true)])
	_check("tq_cap_deep_copy", _mat_orb_trait(deep[3].traits) == [] and _amp(deep[3], "2") == _amp(XGear.create("weapon", DAGGER, s), "2"),
		[_mat_orb_trait(deep[3].traits), _amp(deep[3], "2")])

	# 同一项属性跨族只算阶最高 3 颗（九.6）：烈焰、寒霜、厚土、雷霆各一颗归真，魔法攻击只算 3 颗；寒霜的魔防、雷霆的雷电伤害照给
	var fams := [1, 2, 3, 4]
	var cross := []
	for f in fams:
		var gc := _blade(s, "x%d" % f)
		_inlay(s, gc, int(cfg.families[f].ids[4]))
		cross.append(gc)
	var vc := XTianqiOrbs.views(cross)
	var mats := vc.map(func(e): return _mat_orb_trait(e.traits))
	_check("tq_attr_cap_cross", mats == [[1.06], [1.06], [1.06], []], mats)
	_check("tq_attr_cap_others", vc[1].traits.any(func(t): return t.has("_codexOrb") and int(t.code) == 21 and int(t.dataId) == 5 and absf(float(t.value) - 1.06) < 1e-6)
		and _amp(vc[3], "5") == snappedf(_amp(XGear.create("weapon", DAGGER, s), "5") + 0.1, 0.0001), [vc[1].traits, _amp(vc[3], "5")])
	XTianqiOrbs.ATTR_CAP = false
	_check("tq_attr_cap_off", XTianqiOrbs.views(cross).map(func(e): return _mat_orb_trait(e.traits)) == [[1.06], [1.06], [1.06], [1.06]])
	XTianqiOrbs.ATTR_CAP = true

	# 特性 22 小表（Kyo 11-26 事项81）：长生归真 最大生命 +6%、每回合回复 +15%；三颗 45%
	_check("tq_small_table", [1, 2, 3, 4, 5].map(func(r): return XTianqiOrbs.line_value("HRG", r)) == [1, 3, 6, 10, 15]
		and XTianqiOrbs.line_value("CRI", 5) == 15 and XTianqiOrbs.line_value("MRG", 5) == 15 and XTianqiOrbs.line_value("MHP", 5) == 6)
	var lifes := []
	for i in 4:
		var ga := _blade(s, "l%d" % i)
		ga["augmentSlots"] = [XOrbs.ARMOR_TYPE]
		XOrbs.ensure(ga)
		_inlay(s, ga, int(cfg.families[11].ids[4]))
		lifes.append(ga)
	var hrg := 0.0
	for e in XTianqiOrbs.views(lifes):
		for t in e.traits:
			if t.has("_codexOrb") and int(t.code) == 22 and int(t.dataId) == 7:
				hrg += float(t.value)
	_check("tq_small_hrg_45", absf(hrg - 0.45) < 1e-6, hrg)
	_check("tq_small_item_text", cfg.items[str(int(cfg.families[11].ids[4]))].effects == ["最大生命+6%", "每回合生命回复（最大生命）+15%"], cfg.items[str(int(cfg.families[11].ids[4]))].effects)
	XTianqiOrbs.SMALL_ON = false
	_check("tq_small_off", XTianqiOrbs.line_value("HRG", 5) == 6)
	XTianqiOrbs.SMALL_ON = true

	# 小猫持剑翻倍（Kyo 11-26 事项81：新表值也 ×2，翻倍后封顶照算，超的从翻倍那份扣）
	var base_d := _amp(XGear.create("weapon", DAGGER, s), "2")
	var sv := XCat.sword_view(four[0])
	_check("tq_cat_mark", XTianqiOrbs.sword_mult(sv) == 2 and XTianqiOrbs.sword_mult(four[0]) == 1)
	var v1: Dictionary = XTianqiOrbs.views([sv])[0]
	_check("tq_cat_x2", _mat_orb_trait(v1.traits) == [1.12] and _amp(v1, "2") == snappedf(base_d * 2 + 0.2, 0.0001), [_mat_orb_trait(v1.traits), _amp(v1, "2")])
	var v3 := XTianqiOrbs.views([sv, four[1], four[2]])
	_check("tq_cat_x2_capped", _mat_orb_trait(v3[0].traits) == [1.06] and _amp(v3[0], "2") == snappedf(base_d * 2 + 0.1, 0.0001)
		and XTianqiLedger.orb_amplify(v3[0]).get("2", 0.0) + XTianqiLedger.orb_amplify(v3[1]).get("2", 0.0) + XTianqiLedger.orb_amplify(v3[2]).get("2", 0.0) - 0.3 < 1e-9,
		[_mat_orb_trait(v3[0].traits), _amp(v3[0], "2")])
	XTianqiOrbs.CAT_SWORD_X2 = false
	var v0: Dictionary = XTianqiOrbs.views([sv])[0]
	_check("tq_cat_x2_off", _mat_orb_trait(v0.traits) == [1.06] and _amp(v0, "2") == snappedf(base_d * 2 + 0.1, 0.0001), [_mat_orb_trait(v0.traits), _amp(v0, "2")])
	XTianqiOrbs.CAT_SWORD_X2 = true

	# 说明卡（P2-1）：单件按新表，已是视图的不重复换
	var cv = XTianqiOrbs.card_view(four[0])
	_check("tq_card_view", _amp(cv, "2") == snappedf(base_d + 0.1, 0.0001) and _amp(XTianqiOrbs.card_view(cv), "2") == _amp(cv, "2"), _amp(cv, "2"))
	_check("tq_cap_text", str(XDB.rec("Items", 2947).note).contains("text=" + XTianqiOrbs.CAP_TEXT + " size=")
		and str(XDB.rec("Items", 3301).note).contains("text=" + XTianqiOrbs.CAP_TEXT + " size="))
	# T550（T518 复核 P3-5）：运行期切换 SMALL_ON／ATTR_CAP 不必手动 clear_cache，config 与物品视图立刻刷新
	var life5_id := int(cfg.families[11].ids[4])
	var _warm_l5 := XDB.rec("Items", life5_id)
	var _warm_w1 := XDB.rec("Items", 3301)
	XTianqiOrbs.SMALL_ON = false
	var cfg_s_off := XOrbs.config()
	var l5_off := XDB.rec("Items", life5_id)
	XTianqiOrbs.SMALL_ON = true
	var cfg_s_on := XOrbs.config()
	var l5_on := XDB.rec("Items", life5_id)
	_check("t550_p35_small_on_runtime_cache",
		cfg_s_off.items[str(life5_id)].effects == ["最大生命+6%", "每回合生命回复（最大生命）+6%"]
		and str(l5_off.description).contains("每回合生命回复（最大生命）+6%")
		and not str(l5_off.description).contains("+15%")
		and cfg_s_on.items[str(life5_id)].effects == ["最大生命+6%", "每回合生命回复（最大生命）+15%"]
		and str(l5_on.description).contains("每回合生命回复（最大生命）+15%"),
		[cfg_s_off.items[str(life5_id)].effects, l5_off.description, cfg_s_on.items[str(life5_id)].effects])
	XTianqiOrbs.ATTR_CAP = false
	var n2947_off := str(XDB.rec("Items", 2947).note)
	var n3301_off := str(XDB.rec("Items", 3301).note)
	XTianqiOrbs.ATTR_CAP = true
	var n2947_on := str(XDB.rec("Items", 2947).note)
	var n3301_on := str(XDB.rec("Items", 3301).note)
	_check("t550_p35_attr_cap_runtime_cache",
		n2947_off.contains("text=" + XTianqiOrbs.CAP_TEXT_OLD + " size=")
		and not n2947_off.contains("text=" + XTianqiOrbs.CAP_TEXT + " size=")
		and n3301_off.contains("text=" + XTianqiOrbs.CAP_TEXT_OLD + " size=")
		and not n3301_off.contains("text=" + XTianqiOrbs.CAP_TEXT + " size=")
		and n2947_on.contains("text=" + XTianqiOrbs.CAP_TEXT + " size=")
		and n3301_on.contains("text=" + XTianqiOrbs.CAP_TEXT + " size="),
		[n2947_off.contains(XTianqiOrbs.CAP_TEXT_OLD), n3301_off.contains(XTianqiOrbs.CAP_TEXT_OLD),
		 n2947_on.contains(XTianqiOrbs.CAP_TEXT), n3301_on.contains(XTianqiOrbs.CAP_TEXT)])

	# T550（T518 复核 P3-5）：param_cap／cap_actor_hrg 调 cap_drops 前先滤普通坐骑，老档坐骑镶高阶同族珠不再把身上第 3 件踢出计额
	var ma: XActor = s.members()[0]
	var saved_eq := ma.equips.duplicate()
	for idx in ma.equips.size():
		ma.equips[idx] = null
	var mslots := ma.equip_slots()
	var mount_slot := mslots.find(XTianqiGear.MOUNT)
	var mt := XGear.create("armor", 4472, s)  # 白马（普通坐骑 etype 16）
	mt["instanceId"] = "t550_p35_mount"
	mt["augmentSlots"] = [XOrbs.ARMOR_TYPE]
	XOrbs.ensure(mt)
	_inlay(s, mt, int(cfg.families[11].ids[4]))  # 坐骑镶 5 阶长生
	if mount_slot >= 0:
		ma.equips[mount_slot] = mt
	var armor_ets := [3, 4, 5]
	for ai in armor_ets.size():
		var sl := mslots.find(armor_ets[ai])
		var ga := XGear.create("armor", 1, s)
		ga["instanceId"] = "t550_p35_a%d" % ai
		ga["traits"] = []
		ga["augmentSlots"] = [XOrbs.ARMOR_TYPE]
		XOrbs.ensure(ga)
		_inlay(s, ga, int(cfg.families[11].ids[3]))  # 身上 3 件各镶 4 阶长生（MHP +5%×3 = +15%，HRG +10%×3 = +30%）
		if sl >= 0:
			ma.equips[sl] = ga
	var art_slot := mslots.find(XTianqiGear.ARTIFACT)
	var hub := XGear.create("armor", 7940, s)  # 成长神器 "头顶"（hubris 桶）
	hub["instanceId"] = "t550_p35_hub"
	hub["traits"] = [{"code": 21.0, "dataId": 0.0, "value": 1.20}]  # hub_traits = +20%；加 3 颗 4 阶长生 +15% = +35% > 30%（超 5%）
	if art_slot >= 0:
		ma.equips[art_slot] = hub
	ma.refresh_passive()
	ma.param_mark_dirty()
	var pcap_base := 1.35
	XTianqiLedger.CAP_NINE = true  # T687 起合用顶默认关，这条守回退路径的宝珠计额
	var pcap_f := XTianqiLedger.param_cap(ma, 0, pcap_base, 1.0)
	XTianqiLedger.CAP_NINE = false
	var pcap_expect := (pcap_base - 0.05) / pcap_base
	var hrg_capped := XTianqiLedger.cap_actor_hrg(ma, 0.35, 0.0, 0.0, 0.0)
	_check("t550_p35_param_cap_filters_mount",
		mount_slot >= 0 and ma.equips[mount_slot] == mt and XTianqiGear.plain_mount(mt) and absf(pcap_f - pcap_expect) < 1e-6,
		[mount_slot, mount_slot >= 0 and ma.equips[mount_slot] == mt, XTianqiGear.plain_mount(mt), pcap_f, pcap_expect])
	_check("t550_p35_hrg_filters_mount",
		absf(hrg_capped - 0.35) < 1e-6,
		[hrg_capped, 0.35])
	ma.equips = saved_eq
	ma.refresh_passive()
	ma.param_mark_dirty()

	_check("tq_cap_filter", XOrbs.filter_traits(vs.reduce(func(acc, e): return acc + e.traits, []), four).filter(func(t): return t.has("_codexOrb") and int(t.dataId) == 4).size() == 3)

	# 鉴定不出旧宝珠
	s.gain_item(3031, 200)
	var idf := XOrbs.identify(s, 3031, 200)
	var got: Array = idf.get("outputs", []).map(func(x): return int(x.id))
	_check("tq_identify_new_only", idf.ok and got.all(func(id): return cfg.items.has(str(id))) and got.any(func(id): return id >= 3301), got)

	# 掉落、地图
	var drop_in := [{"kind": 1, "id": 2052, "chance": 1.0}, {"kind": 1, "id": 2947, "chance": 1.0}, {"kind": 2, "id": 2052, "chance": 1.0}]
	_check("tq_drop_rows", XTianqiOrbs.drop_rows(s, drop_in).map(func(r): return [int(r.kind), int(r.id)]) == [[1, 2947], [2, 2052]])
	XTextFix.clear_cache()
	var m64 := XDB.map(64)
	var frag_cmds := []
	var toasts := []
	for p in m64.events[1].pages:
		for k in p.list.size():
			var c: Dictionary = p.list[k]
			if int(c.code) == 126 and int(c.parameters[0]) == FRAG:
				frag_cmds.append(int(c.parameters[3]))
				toasts.append(str(p.list[k + 1].parameters[0]))
	_check("tq_map_no_legacy", _legacy_gifts(m64).is_empty() and _legacy_gifts(XDB.map(132)).is_empty() and _legacy_gifts(XDB.map(155)).is_empty())
	_check("tq_map_fragments", frag_cmds.size() >= 4 and frag_cmds.all(func(n): return n == 9) and toasts.all(func(t): return t.contains("获得了9枚宝珠残片！") and not t.contains("黑荆棘")), [frag_cmds, toasts])

	await _check_t966_naming(s, a)

	# ---- 三、回退开关 ----
	XTianqiOrbs.TABLE = false
	XTianqiOrbs.clear_cache()
	XTextFix.clear_cache()
	_check("off_config_raw", is_same(XOrbs.config(), XDB.table("CodexOrbs")) and XOrbs.config().families.size() == 16)
	_check("off_no_new_items", XDB.rec("Items", 3301).is_empty())
	_check("off_item_text", str(XDB.rec("Items", 2947).note).contains("text=物理伤害+10% size="))
	_check("off_map_legacy", not _legacy_gifts(XDB.map(64)).is_empty())
	var gx := _blade(s, "x")
	_inlay(s, gx, FIRE5)
	_check("off_view_identity", is_same(XTianqiOrbs.views([gx])[0], gx))
	XTianqiOrbs.TABLE = true
	XTianqiOrbs.clear_cache()

	# ---- 二、西游档 ----
	var x := XState.new_game(3, 1, [8, 9, 10])
	XState.current = x
	XTextFix.sync_mode()
	XTextFix.clear_cache()
	var xc := XOrbs.config()
	_check("xy_config_raw", is_same(xc, XDB.table("CodexOrbs")) and xc.families.size() == 16 and int(xc.legacyShare) == 50)
	_check("xy_no_new_items", XDB.rec("Items", 3301).is_empty() and XDB.rec("Items", 3310).is_empty())
	_check("xy_item_text", is_same(XDB.rec("Items", 2947), XDB.table("Items")[2947]))
	_check("xy_map_legacy", _legacy_gifts(XDB.map(64)).size() == 4)
	_check("xy_drop_rows", XTianqiOrbs.drop_rows(x, drop_in) == drop_in)
	var gy := _blade(x, "y")
	_inlay(x, gy, FIRE5)
	var lst := [gy]
	_check("xy_view_identity", is_same(XTianqiOrbs.views(lst), lst))
	var wy := _wear(x, gy)
	var ay: XActor = wy[0]
	_check("xy_all_traits_raw", _mat_orb_trait(ay.all_traits()) == [1.3], _mat_orb_trait(ay.all_traits()))
	_check("xy_socket_row_plain", not XGearDetail.socket_rows(gy).any(func(r): return str(r[0]).contains("火焰伤害+")))

	# T966 西游档 90 颗原表宝珠＋5 枚神秘珠＋170＋709＋UI 文案逐条不变
	var raw_items: Array = XDB.table("Items")
	var xy_all_kept := true
	var xy_bad := []
	for id in range(2947, 3032):
		var cur := XDB.rec("Items", id)
		var raw: Dictionary = raw_items[id]
		if str(cur.get("name", "")) != str(raw.get("name", "")) or int(cur.get("iconIndex", 0)) != int(raw.get("iconIndex", 0)) \
				or str(cur.get("description", "")) != str(raw.get("description", "")) or str(cur.get("note", "")) != str(raw.get("note", "")):
			xy_all_kept = false
			xy_bad.append(id)
	var xy170 := XDB.rec("Items", 170)
	_check("t966_xy_items_unchanged", xy_all_kept and str(xy170.get("name", "")) == "雷电宝珠" and int(xy170.get("iconIndex", 0)) == 1793, xy_bad)
	_check("t966_xy_709_still_sold", XShopStock.prepare_policy([[0, 709, 0, 0]]).size() == 1 and not XTianqiSlotSwap.hides(106, 20))
	var xy_sug := XGuide.panel_suggestions(x, ay, {"now": {"cri": 0.0, "hit": 0.0, "crit": 0.0, "settle": 1.0}, "diff": {"atk": 1.0, "mat": 1.0}})
	_check("t966_xy_guide_unchanged", xy_sug.any(func(r): return str(r.get("text", "")).contains("宝珠·鹰眼")), xy_sug)
	await _check_t966_storage_order(x, [2947, 2952, 2951], "xy")
	var xy_bag := XItemScene.new()
	xy_bag.orb_query = "神耀"
	_check("t966_xy_no_orb_search", not xy_bag.can_search_orbs()
		and xy_bag.entries().any(func(e): return int(e.rec.id) == 2947))
	xy_bag.free()
	var xy_help := XHelpCard.desc_params(XDB.rec("Items", 2947), 0)
	_check("t966_xy_help_quality", xy_help.any(func(r): return str(r[0]).begins_with("品质："))
		and not xy_help.any(func(r): return str(r[0]).begins_with("品阶：")))

	XState.current = null
	XTextFix.sync_mode()
	XTextFix.clear_cache()
	kit.teardown()
	for pl in XSound._players:
		if is_instance_valid(pl):
			pl.stop()
			pl.stream = null
	await get_tree().create_timer(0.1, true, false, true).timeout
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _check_t966_naming(s: XState, a: XActor) -> void:
	XState._become_current(s)
	var cfg := XOrbs.config()
	var exp_tiers := ["裂纹", "粗粝", "明净", "无瑕", "神耀"]
	var exp_sets := ["雷火裁决", "裂魔刃", "冻牢", "铁岩盾", "复苏之泉", "怒刃", "夜袭", "爆雷闪", "圣岩重誓", "夜雾步"]
	var exp_fams := [
		["斩铁", 2429], ["炼狱火", 2388], ["永冻", 2389], ["黑岩", 2393], ["疾雷", 2390], ["古藤", 2392],
		["秘瞳", 2430], ["净光", 2394], ["永夜", 2395], ["慈悲露", 2392], ["重铠", 2429], ["心脉", 2392],
		["魔井", 2430], ["残影步", 2391], ["猎瞳", 2430], ["棱镜", 2430], ["深潮", 2391], ["暴风眼", 2390],
	]
	var exp_bands := [
		[3027, "尘封", 2393, "1～6层"],
		[3028, "微醒", 2391, "7～12层"],
		[3029, "深藏", 2430, "13～18层"],
		[3030, "圣封", 2394, "19～25层"],
		[3031, "原初", 2395, "26～顶层"],
	]
	_check("t966_tiers_5", cfg.tiers == exp_tiers and [1, 2, 3, 4, 5].map(func(r): return XTianqiOrbSets.tier_name(r)) == exp_tiers, cfg.tiers)
	var got_sets := (cfg.sets as Array).map(func(x): return str(x.name))
	var got_sets_mod := []
	for si in range(10):
		got_sets_mod.append(XTianqiOrbSets.orb_set_name(si))
	_check("t966_sets_10", got_sets == exp_sets and got_sets_mod == exp_sets, [got_sets, got_sets_mod])

	# 逐颗核对 90 颗新宝珠（2947..3026＋3301..3310）的名字、图标、说明与组件行
	var orb_bad := []
	var ui_corpus := []
	for fi in range(18):
		var fam: Dictionary = cfg.families[fi]
		var want_fam_name := str(exp_fams[fi][0])
		var want_icon := int(exp_fams[fi][1])
		var want_sets: Array = (fam.get("sets", []) as Array).map(func(si): return exp_sets[int(si)])
		if str(fam.name) != want_fam_name:
			orb_bad.append(["fam_name", fi, fam.name, want_fam_name])
		for r in range(5):
			var id := int(fam.ids[r])
			var rec := XDB.rec("Items", id)
			var tier := str(exp_tiers[r])
			var want_name := want_fam_name
			var want_col := XUiSkin.quality_color(r + 1)
			var want_grade := 4 if r < 3 else 5
			var fx: Array = cfg.items[str(id)].effects
			var desc := str(rec.get("description", ""))
			var note := str(rec.get("note", ""))
			var slot_short := "武器孔" if str(fam.slot) == XOrbs.WEAPON_TYPE else "防具孔"
			var want_desc_lines := ["%s（镶%s）" % [str(fam.role), slot_short], "\n".join(fx),
				"所属共鸣：" + ("、".join(want_sets) if not want_sets.is_empty() else "暂无")]
			var want_desc := "\n".join(want_desc_lines)
			if str(rec.get("name", "")) != want_name or int(rec.get("iconIndex", 0)) != want_icon or desc != want_desc \
					or not XQuality.list_color(rec).is_equal_approx(want_col) or XQuality.show_grade(rec) != want_grade:
				orb_bad.append([id, rec.get("name"), want_name, rec.get("iconIndex"), want_icon, desc, want_desc, XQuality.list_color(rec), want_col, XQuality.show_grade(rec)])
			for x in fx:
				if not note.contains("text=%s size=" % str(x)):
					orb_bad.append(["note_fx", id, x])
			if want_sets.is_empty():
				if not note.contains("text=所属共鸣：暂无 size="):
					orb_bad.append(["note_no_set", id])
			else:
				if not note.contains("text=所属共鸣：%s size=" % "、".join(want_sets)):
					orb_bad.append(["note_set", id, want_sets])
			ui_corpus.append(str(rec.get("name", "")))
			ui_corpus.append(desc)
			ui_corpus.append(note)
	_check("t966_90_orbs_exact", orb_bad.is_empty(), orb_bad.slice(0, 6))
	var orb := XDB.rec("Items", 2947)
	var orb_color := XUiSkin.quality_color(1)
	var armor := XDB.rec("Armors", 2947)
	var weapon := XDB.rec("Weapons", 1).duplicate()
	weapon["id"] = 2947
	weapon["meta"] = {"quality": "9"}
	_check("t966_orb_color_typed", XQuality.list_color(orb) == orb_color and XTreasurePopup.name_color(orb) == orb_color)
	_check("t966_same_id_weapon_keeps_color", XQuality.list_color(weapon) == XQuality.color(weapon)
		and XTreasurePopup.name_color(weapon) == XUiSkin.quality_color(XQuality.show_grade(weapon)))
	_check("t966_same_id_armor_keeps_color", XQuality.list_color(armor) == XQuality.color(armor)
		and XTreasurePopup.name_color(armor) == XUiSkin.quality_color(XQuality.show_grade(armor)))
	var help := XHelpCard.content(orb)
	var rank_rows := help.filter(func(r): return str(r[0]).contains("品阶：裂纹"))
	_check("t966_legacy_orb_help_tier", rank_rows.size() == 1 and XHelpCard._css(str(rank_rows[0][2])) == orb_color
		and not help.any(func(r): return str(r[0]).contains("品质：")), rank_rows)
	_check_t966_hover_cards(s, a, exp_tiers)

	# 逐颗核对 5 枚神秘珠（3027..3031）
	var band_bad := []
	for bi in range(5):
		var spec: Array = exp_bands[bi]
		var id := int(spec[0])
		var bname := str(spec[1])
		var icon := int(spec[2])
		var span := str(spec[3])
		var rec := XDB.rec("Items", id)
		var desc := str(rec.get("description", ""))
		var note := str(rec.get("note", ""))
		if str(rec.get("name", "")) != "神秘珠·" + bname or int(rec.get("iconIndex", 0)) != icon:
			band_bad.append([id, rec.get("name"), rec.get("iconIndex")])
		if not desc.contains(span) or not note.contains("封印：%s（源自%s）" % [bname, span]):
			band_bad.append(["span", id, desc, note])
		var b_row: Dictionary = cfg.bands[bi]
		for r in range((b_row.weights as Array).size()):
			var w := int(b_row.weights[r])
			if w > 0 and not note.contains("text=品阶概率：%s %d%% size=" % [exp_tiers[r], w]):
				band_bad.append(["weight", id, r, w])
		ui_corpus.append(str(rec.get("name", "")))
		ui_corpus.append(desc)
		ui_corpus.append(note)
	_check("t966_5_bands_exact", band_bad.is_empty(), band_bad)

	# 170 改名引雷髓，709 启封商店下架，旧 91 颗保持原名
	var it170 := XDB.rec("Items", 170)
	_check("t966_170_709_legacy",
		str(it170.get("name", "")) == "引雷髓" and int(it170.get("iconIndex", 0)) == 1793
		and XShopStock.prepare_policy([[0, 709, 0, 0]]).is_empty() and XTianqiSlotSwap.hides(106, 20)
		and str(XDB.rec("Items", 56).get("name", "")) == "宝珠:诺彼修的烈焰"
		and str(XDB.rec("Items", 2000).get("name", "")) == "宝珠:黑荆棘",
		[it170.get("name"), XShopStock.prepare_policy([[0, 709, 0, 0]]), XDB.rec("Items", 56).get("name")])
	ui_corpus.append(str(it170.get("name", "")))

	# 收集启封全部界面与说明文案（宝珠坊全页、图谱详情、说明卡、向导、大厅向导、Map181 吐司）
	for si in range(10):
		var fam_names: Array = (cfg.sets[si].families as Array).map(func(fi): return str(cfg.families[int(fi)].name))
		ui_corpus.append_array(XTianqiOrbSets.shop_detail_lines(si, fam_names))
	for id_hc in [2947, 2982, 2992, 3012, 3027, 3030, 3031, 3301, 3310]:
		for row_hc in XHelpCard.content(XDB.rec("Items", id_hc)):
			ui_corpus.append(str(row_hc[0]))
	var g_hc := _blade(s, "hc")
	_inlay(s, g_hc, 2951)
	for row_sk in XGearDetail.socket_rows(g_hc, a):
		ui_corpus.append(str(row_sk[0]))
	for row_gc in XHelpCard.detail_rows(g_hc, 300.0):
		ui_corpus.append(str(row_gc[0]))
	var sug := XGuide.panel_suggestions(s, a, {"now": {"cri": 0.0, "hit": 0.0, "crit": 0.0, "settle": 1.0}, "diff": {"atk": 1.0, "mat": 1.0}})
	_check("t966_guide_new_name", sug.any(func(r): return str(r.get("text", "")).contains("镶嵌「猎瞳」")), sug)
	for r in sug:
		ui_corpus.append(str(r.get("text", "")))
	var m4 := XDB.map(4)
	var ev71: Dictionary = m4.events[71]
	for cmd in ev71.pages[0].list:
		if int(cmd.code) == 401:
			var t := str(cmd.parameters[0])
			if t.contains("宝珠") or t.contains("神秘珠") or t.contains("鉴定一半得"):
				var rw := XTianqiHallText.rewrite_message(s, 4, 71, {"lines": [t]})
				ui_corpus.append_array(rw.get("lines", []))
	var m181 := XDB.map(181)
	for cmd in m181.events[4].pages[0].list:
		if int(cmd.code) == 355:
			ui_corpus.append(str(cmd.parameters[0]))

	# 90 颗宝珠两列列表最宽测量（含角标小点＋×99，两列均不出省略号）与装备菜单前缀格式
	var prev_skin_item := XUiSkin.FORCE
	XUiSkin.FORCE = true
	var bag_check := XItemScene.new()
	add_child(bag_check)
	await get_tree().process_frame
	var lst: XSkinList = bag_check.skin.list
	var body_f := XUiSkin.font("body")
	var num_f := XUiSkin.font("num")
	var ellip_bad := []
	for col_cell in [0, 1]:
		var cr := lst.cell_rect(col_cell)
		var avail_w := (cr.end.x - 14.0) - (cr.position.x + 14.0 + float(lst.icon_size) + 10.0)
		var col_lay := XSkinList.compute_right_columns(avail_w, "×99", "", false, 0.0, num_f, body_f, lst.right_size, lst.right_size - 3, false)
		var max_w := maxf(0.0, float(col_lay.max_w) - 14.0)  # 扣去新物品金点 14px
		for fi in range(18):
			var fam: Dictionary = cfg.families[fi]
			for r in range(5):
				var nm := str(XDB.rec("Items", int(fam.ids[r])).get("name", ""))
				var fit := XSkinList.fit_text(body_f, nm, max_w, lst.font_size, lst.min_font_size)
				if str(fit[0]).contains("…") or str(fit[0]) != nm:
					ellip_bad.append([col_cell, nm, fit])
	bag_check.queue_free()
	await get_tree().process_frame
	XUiSkin.FORCE = prev_skin_item
	_check("t966_90_orbs_no_ellipsis_in_2col", ellip_bad.is_empty(), ellip_bad.slice(0, 6))

	var aug_acts := XItemScene.augment_actions(g_hc)
	_check("t966_equip_menu_no_dup_prefix",
		aug_acts.size() >= 1 and str(aug_acts[0].text).contains("武器孔：\\c[0]\\i[2429]斩铁")
		and not str(aug_acts[0].text).contains("宝珠·") and not str(aug_acts[0].text).contains("·神耀")
		and not str(aug_acts[0].text).contains("武器宝珠") and not str(aug_acts[0].text).contains(":"),
		aug_acts)

	# D553 补充：同族五阶不合并、高阶在前排序、详情卡与品阶行双处上色、纯文字确认框带出品阶
	s.items = {}
	for gid in range(2947, 2952):
		s.gain_item(gid, 1)
	s.gain_item(2952, 1)
	s.gain_item(170, 1)
	var bag_sort := XItemScene.new()
	add_child(bag_sort)
	await get_tree().process_frame
	var bag_ids: Array = bag_sort.entries().map(func(e): return int(e.rec.get("id", 0)))
	var list_ids: Array = XOrbs.list(g_hc, 0, s).filter(func(e): return not e.rec.is_empty()).map(func(e): return int(e.rec.get("id", 0)))
	var wh_ids: Array = XWarehouse.carried(s, "item").map(func(e): return int(e.rec.get("id", 0)))
	var shop_sell := XShop.new()
	add_child(shop_sell)
	await get_tree().process_frame
	var sell_ids: Array = shop_sell._make_sell_data().map(func(e): return int(e.rec.get("id", 0)))
	shop_sell.queue_free()
	bag_sort.open_search()
	bag_sort.orb_search.edit.text_submitted.emit("斩铁")
	var found_by_name := bag_sort.entries().map(func(e): return int(e.rec.id))
	bag_sort.open_search()
	bag_sort.orb_search.closed.emit("")
	var kept_on_cancel := bag_sort.orb_query == "斩铁"
	bag_sort.open_search()
	bag_sort.orb_search.edit.text_submitted.emit("神耀")
	var found_by_tier := bag_sort.entries().map(func(e): return int(e.rec.id))
	bag_sort.open_search()
	bag_sort.orb_search.edit.text_submitted.emit("")
	var cleared := bag_sort.entries().map(func(e): return int(e.rec.id)) == bag_ids
	bag_sort.open_search()
	bag_sort.orb_search.edit.text_submitted.emit("斩铁")
	bag_sort._mode = "list"
	bag_sort._refresh()
	var title_list := bag_sort.skin.list_title if bag_sort.skin != null else ""
	bag_sort._click_ok()
	await get_tree().process_frame
	_check("t966_search_title_kept", bag_sort._mode == "action" and title_list == "物品（已筛选）"
		and bag_sort.skin.list_title == title_list, [bag_sort._mode, title_list, bag_sort.skin.list_title if bag_sort.skin != null else null])
	_check("t966_search_orb_name", found_by_name == [2951, 2950, 2949, 2948, 2947], found_by_name)
	_check("t966_search_orb_tier", found_by_tier == [2951], found_by_tier)
	_check("t966_search_cancel_and_clear", kept_on_cancel and cleared)
	bag_sort.queue_free()
	await get_tree().process_frame
	var orb_shop_chk := XOrbShop.new()
	add_child(orb_shop_chk)
	await get_tree().process_frame
	var inv_ids := orb_shop_chk.inventory()
	orb_shop_chk.dismantle_detail(2951)
	await get_tree().process_frame
	orb_shop_chk.tree.index = 0
	orb_shop_chk.tree.ok()
	await get_tree().process_frame
	var dis_confirm_title := str(orb_shop_chk.tree.dialog.title) if orb_shop_chk.tree.dialog != null else ""
	var dis_confirm_body := str(orb_shop_chk.tree.dialog.body) if orb_shop_chk.tree.dialog != null else ""
	orb_shop_chk.queue_free()
	await get_tree().process_frame
	var want_order := [170, 2951, 2950, 2949, 2948, 2947, 2952]
	_check("t966_sort_same_family_desc",
		bag_ids == want_order and list_ids == [2951, 2950, 2949, 2948, 2947, 2952]
		and wh_ids == want_order and sell_ids == want_order and inv_ids == [2951, 2950, 2949, 2948, 2947, 2952],
		[bag_ids, list_ids, wh_ids, sell_ids, inv_ids])
	var cd_r5 := XSkinItemPage.card_data(XDB.rec("Items", 2951), false)
	var kv_set3 := XTianqiOrbSets.shop_detail_kv(3, ["黑岩", "重铠", "心脉"])
	var tier_row_spans: Array = kv_set3[3].get("spans", [])
	_check("t966_card_tier_line_colored",
		str(cd_r5.title) == "斩铁" and (cd_r5.title_color as Color).is_equal_approx(XUiSkin.quality_color(5))
		and str(cd_r5.subtitle) == "宝珠 · 神耀"
		and cd_r5.get("subtitle_spans", []).size() == 2
		and (cd_r5.subtitle_spans[1][1] as Color).is_equal_approx(XUiSkin.quality_color(5))
		and tier_row_spans.size() >= 10 and (tier_row_spans[0][1] as Color).is_equal_approx(XUiSkin.quality_color(1)),
		[cd_r5.title, cd_r5.subtitle, cd_r5.get("subtitle_spans"), tier_row_spans])
	# T966 收口：两件／三件的五档数逐个用品阶色、任何宽度都不拆行；并列元素写全、各用自己的颜色
	var span_bad := []
	var span_font := XUiSkin.font("body")
	for si in 10:
		var kvs := XTianqiOrbSets.shop_detail_kv(si, ["甲", "乙", "丙"])
		for row_i in [1, 2]:
			var txt := str(kvs[row_i].text)
			var sp_list: Array = kvs[row_i].spans
			if "".join(PackedStringArray(sp_list.map(func(p): return str(p[0])))) != txt:
				span_bad.append([si, "join", txt])
			var nums := RegEx.create_from_string("\\d+(?:/\\d+){4}%").search(txt)
			var cols := []
			for p in sp_list:
				if RegEx.create_from_string("^\\d+%?$").search(str(p[0])) != null:
					cols.append(p[1])
			if nums == null or cols != range(1, 6).map(func(r): return XOrbs.tier_color(r)):
				span_bad.append([si, "tier_color", txt, cols])
				continue
			for w in range(150, 330, 6):
				var cuts := XSkinText.wrap_ranges(txt, span_font, XUiSkin.FS_AUX, float(w)).map(func(rg): return rg.x)
				if cuts.any(func(c): return c > nums.get_start() and c < nums.get_end()):
					span_bad.append([si, "split", w, txt])
					break
	var yy: Array = XTianqiOrbSets.shop_detail_kv(8, ["甲", "乙", "丙"])[1].spans
	var el_cols := {}
	for p in yy:
		el_cols[str(p[0])] = p[1]
	_check("t966_set_value_spans", span_bad.is_empty()
		and el_cols.get("物理") == XStatText.COLORS.atk
		and el_cols.get("大地") == Color(XHelpCard.ELEMENT_COLORS[4])
		and el_cols.get("神圣伤害") == Color(XHelpCard.ELEMENT_COLORS[8]), [span_bad, el_cols])
	_check("t966_card_attr_one_per_line",
		str(cd_r5.desc) == "物理输出" and cd_r5.sections[0].title == "镶武器孔"
		and cd_r5.sections[0].kv_rows.map(func(r): return [r.label, r.text]) == [["物理伤害", "+10%"], ["物攻", "+6%"]],
		[cd_r5.desc, cd_r5.sections])   # T1009：属性从说明里挪到「镶武器孔」一节，一项一行
	_check("t966_plain_names_confirm_and_sell",
		XOrbs.plain_name(2966, s) == "黑岩（神耀）" and XOrbs.plain_name(3031, s) == "神秘珠·原初"
		and dis_confirm_body.contains("斩铁（神耀）") and dis_confirm_body.contains("分解 1 颗 → 宝珠残片 +31"),
		[XOrbs.plain_name(2966, s), XOrbs.plain_name(3031, s), dis_confirm_title, dis_confirm_body])

	var prev_skin := XSkinMenuTreePage.ENABLED
	XSkinMenuTreePage.ENABLED = false
	s.gain_item(3031, 1)
	s.gain_item(2947, 1)
	var shop := XOrbShop.new()
	add_child(shop)
	await get_tree().process_frame
	for entry in shop.log:
		ui_corpus.append_array(entry.get("info", []))
		for rr in entry.get("rows", []):
			ui_corpus.append(str(rr.get("label", "")))
	# 遍历首页各子页（鉴定详情、兑换、分解、分布、共鸣图谱）
	for btn_label in ["鉴定神秘珠", "残片换神秘珠", "分解宝珠", "楼层与品质分布", "共鸣图谱与当前配装"]:
		var rows_now: Array = shop.choice.rows
		var idx := rows_now.find_custom(func(r): return str(r.label) == btn_label)
		if idx >= 0:
			shop.choice.index = idx
			shop.choice.ok()
			await get_tree().process_frame
			var last_log: Dictionary = shop.log[-1]
			ui_corpus.append_array(last_log.get("info", []))
			for rr in last_log.get("rows", []):
				ui_corpus.append(str(rr.get("label", "")))
			if btn_label == "共鸣图谱与当前配装":
				for si in range(10):
					shop.choice.index = si
					shop.choice.ok()
					await get_tree().process_frame
					ui_corpus.append_array(shop.log[-1].get("info", []))
					shop.choice.cancel()
					await get_tree().process_frame
			shop.choice.cancel()
			await get_tree().process_frame
	shop.queue_free()
	await get_tree().process_frame
	XSkinMenuTreePage.ENABLED = prev_skin

	var joined_corpus := "\n".join(ui_corpus)
	var forbidden := [
		"锋刃", "烈焰", "寒霜", "厚土", "雷霆", "青木", "秘法", "曜光", "幽影", "春泽",
		"玄甲", "长生", "藏气", "流风", "鹰眼", "灵慧", "沧澜", "啸风",
		"凝砂", "蕴灵", "通玄", "化境", "归真", "冠冕", "神铸",
		"焚雷", "秘锋", "寒渊", "坤岳", "春生", "剑魄", "影猎", "雷鸣", "曜岳", "夜行",
		"灵蕴", "玄藏", "天封", "太初", "黑岩堡", "雷电宝珠",
		"水系伤害", "风系伤害", "19～24层", "25～顶层",
		"紫罗兰", "陨落星", "蓝水晶", "黄宝石", "绿翡翠", "大剑豪", "游侠元帅", "漫游枪手", "骑兵元帅", "暗夜杀手",
		"套装图谱", "宝珠套装", "套装组件", "共鸣套装", "暂不入套",
	]
	var leaked := forbidden.filter(func(w): return joined_corpus.contains(w))
	_check("t966_no_old_names_in_tianqi_ui", leaked.is_empty(), leaked)
	await _check_t966_storage_order(s, [2951, 2947, 2952], "tq")


## 返修 4：90 颗宝珠的原版悬停卡逐张扫（属性、共鸣各一遍，品阶紧跟标题），同号武器、防具、技能不带任何宝珠字样
func _check_t966_hover_cards(s: XState, a: XActor, tiers: Array) -> void:
	var cfg := XOrbs.config()
	var set_fams := []
	for x in cfg.sets:
		set_fams = (x.families as Array).filter(func(f): return str(cfg.families[int(f)].slot) == XOrbs.WEAPON_TYPE)
		if set_fams.size() >= 2:
			break
	var g := _blade(s, "hover", 2)
	for i in 2:
		_inlay(s, g, int(cfg.families[int(set_fams[i])].ids[4]), i)
	var slot := a.equip_slots().find(1)
	var old_eq = a.equips[slot]
	var old_actor = XHelpCard.scene_actor
	_wear(s, g)
	var act := XTianqiOrbSets.active_of(a)
	_check("t966_hover_set_active", not act.is_empty(), set_fams)
	var bad := []
	var same_bad := []
	var orbs := 0
	var same := 0
	for with_actor in [false, true]:
		XHelpCard.scene_actor = a if with_actor else null
		for fam in cfg.families:
			for r in 5:
				var id := int(fam.ids[r])
				var rec := XDB.rec("Items", id)
				var rows := XHelpCard.content(rec)
				var text := "\n".join(rows.map(func(x): return XHelpCard._p43_plain(str(x[0]))))
				orbs += 1
				for fx in cfg.items[str(id)].effects:
					if text.count(str(fx)) != 1:
						bad.append([id, "属性", fx, text])
				if text.count("所属共鸣：") != 1 or text.count("当前生效：") != int(with_actor) or (with_actor and not text.contains("当前生效：" + str(act.name))):
					bad.append([id, "共鸣", text])
				var order := ["镶嵌部位："] + (cfg.items[str(id)].effects as Array) + ["所属共鸣："]
				var at := order.map(func(t): return text.find(str(t)))
				var sorted_at := at.duplicate()
				sorted_at.sort()
				if at != sorted_at:
					bad.append([id, "行序", text])
				if rows.size() < 4 or not str(rows[0][0]).contains(str(fam.name)) or str(rows[1][0]).trim_prefix("\\lock[1]") != "品阶：" + str(tiers[r]) \
						or int(rows[1][1]) != int(XHelpCard.P43_SIZE.head) or XHelpCard._css(str(rows[1][2])) != XUiSkin.quality_color(r + 1) \
						or not XHelpCard._gap_row(rows[2]) or XHelpCard.section_tags(rows, rec).slice(0, 3) != ["head", "head", "gap"] or text.count("品阶：") != 1:
					bad.append([id, "品阶", rows.slice(0, 4)])
		var ids := []
		for fam in cfg.families:
			ids.append_array(fam.ids)
		for b in cfg.bands:
			ids.append(int(b.itemId))
		for table in ["Weapons", "Armors", "Skills"]:
			for id in ids:
				var rec := XDB.rec(table, int(id))
				if rec.is_empty():
					continue
				same += 1
				var shown := [XHelpCard.content(rec)]
				if table != "Skills":
					shown.append_array([XHelpCard.detail_rows(rec, 300.0), XSkinItemPage.card_data(rec)])
				var text := str(shown)
				for word in ["所属共鸣", "当前生效", "品阶：", "宝珠", "裂纹"]:
					if text.contains(word):
						same_bad.append([table, id, word, text.substr(maxi(0, text.find(word) - 60), 160)])
	_check("t966_hover_90_orbs", orbs == 180 and bad.is_empty(), [orbs, bad.size(), bad.slice(0, 3)])
	_check("t966_hover_same_id", same > 400 and same_bad.is_empty(), [same, same_bad.size(), same_bad.slice(0, 6)])
	XHelpCard.scene_actor = old_actor
	a.equips[slot] = old_eq
	a.refresh_passive()
	a.param_mark_dirty()


func _check_t966_storage_order(s: XState, expected: Array, mode: String) -> void:
	XWarehouse.create(s, "<宝珠排序试仓:10>")
	var ids := [2947, 2952, 2951]
	for id in ids:
		s.gain_item(id, 1)
		XWarehouse.deposit(s, "item", XDB.rec("Items", id))
	var stored := XWarehouse.stored(s, "item").map(func(e): return int(e.rec.id))
	_check("t966_%s_warehouse_withdraw_order" % mode, stored == expected, stored)
	var shop := XOrbShop.new()
	add_child(shop)
	await get_tree().process_frame
	for id in ids:
		s.gain_item(id, XOrbs.MAX_ITEMS)
		s.orb_state.returns["item %d" % id] = 1
	shop.returns_menu()
	var rows: Array = shop.tree.rows if shop.tree != null else shop.choice.rows
	var pending := rows.filter(func(r): return r.get("key") == "gem")
	var actual := pending.map(func(r): return XOrbs._return_id(str(r.token)))
	_check("t966_%s_pending_returns_order" % mode, actual == expected, actual)
	shop.queue_free()
	await get_tree().process_frame
